import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_state.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  DashboardBloc({required this._dashboardRepository})
    : super(const DashboardState()) {
    on<DashboardSubscriptionRequested>(_onSubscriptionRequested);
    on<DashboardRefreshRequested>(_onRefreshRequested);
    on<DashboardTopUpSimulated>(_onTopUpSimulated);
    on<DashboardBalanceVisibilityToggled>(_onBalanceVisibilityToggled);
    on<DashboardCleared>(_onCleared);
    on<DashboardSnapshotReceived>(_onSnapshotReceived);
    on<DashboardStreamErrored>(_onStreamErrored);
  }

  final DashboardRepository _dashboardRepository;
  StreamSubscription<DashboardSnapshot>? _subscription;
  int _generation = 0;
  String? _activeUserId;
  final Map<int, int> _inFlightRefreshes = <int, int>{};
  final Set<DashboardSnapshot> _staleReturnedSnapshots = <DashboardSnapshot>{};
  int _nextRefreshId = 0;

  bool get _hasStaleInFlightRefresh =>
      _inFlightRefreshes.values.any((g) => g != _generation);

  Future<DashboardSnapshot> _runTrackedRefresh(int gen) async {
    final id = ++_nextRefreshId;
    _inFlightRefreshes[id] = gen;
    DashboardSnapshot? result;
    try {
      result = await _dashboardRepository.refresh();
      return result;
    } finally {
      if (gen == _generation) {
        _inFlightRefreshes.remove(id);
      } else {
        final stale = result;
        if (stale != null) {
          _staleReturnedSnapshots.add(stale);
          Timer.run(() => _staleReturnedSnapshots.remove(stale));
        }
        // Stale refresh may push into a shared broadcast stream right before
        // returning; keep the guard active through the microtask turn.
        scheduleMicrotask(() => _inFlightRefreshes.remove(id));
      }
    }
  }

  void _ensureSubscription(int gen) {
    if (_subscription != null || isClosed || gen != _generation) {
      return;
    }
    _subscription = _dashboardRepository.watchDashboard().listen(
      (snapshot) {
        if (isClosed || gen != _generation) {
          return;
        }
        if (snapshot.userId != null && _activeUserId != null) {
          if (snapshot.userId == _activeUserId) {
            add(DashboardSnapshotReceived(snapshot, generation: gen));
          }
          return;
        }
        if (!_hasStaleInFlightRefresh) {
          add(DashboardSnapshotReceived(snapshot, generation: gen));
          return;
        }
        // Untagged stream updates may originate from a stale refresh that adds
        // to the broadcast stream right before returning. Defer two microtasks
        // so the stale refresh's finally block records it before we decide.
        scheduleMicrotask(() {
          scheduleMicrotask(() {
            if (!isClosed &&
                gen == _generation &&
                !_staleReturnedSnapshots.contains(snapshot)) {
              add(DashboardSnapshotReceived(snapshot, generation: gen));
            }
          });
        });
      },
      onError: (_, _) {
        if (!isClosed && gen == _generation && !_hasStaleInFlightRefresh) {
          add(DashboardStreamErrored(generation: gen));
        }
      },
    );
  }

  Future<void> _onSubscriptionRequested(
    DashboardSubscriptionRequested event,
    Emitter<DashboardState> emit,
  ) async {
    final gen = ++_generation;
    _activeUserId = event.userId;
    await _subscription?.cancel();
    _subscription = null;
    if (isClosed || gen != _generation) {
      return;
    }
    emit(const DashboardState(status: DashboardStatus.loading));
    try {
      final initial = await _runTrackedRefresh(gen);
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        DashboardState(
          status: DashboardStatus.ready,
          snapshot: initial,
          balanceHidden: state.balanceHidden,
        ),
      );
    } on AppFailure catch (failure) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        DashboardState(
          status: DashboardStatus.failure,
          errorMessage: failure.message,
        ),
      );
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        const DashboardState(
          status: DashboardStatus.failure,
          errorMessage: 'Unable to load dashboard right now.',
        ),
      );
    }

    _ensureSubscription(gen);
  }

  void _onSnapshotReceived(
    DashboardSnapshotReceived event,
    Emitter<DashboardState> emit,
  ) {
    if (event.generation != null && event.generation != _generation) {
      return;
    }
    if (event.snapshot.userId != null &&
        _activeUserId != null &&
        event.snapshot.userId != _activeUserId) {
      return;
    }
    emit(
      state.copyWith(
        status: DashboardStatus.ready,
        snapshot: event.snapshot,
        clearError: true,
      ),
    );
  }

  void _onStreamErrored(
    DashboardStreamErrored event,
    Emitter<DashboardState> emit,
  ) {
    if (event.generation != null && event.generation != _generation) {
      return;
    }
    emit(
      state.copyWith(
        status: DashboardStatus.failure,
        errorMessage: 'Dashboard stream interrupted.',
      ),
    );
  }

  Future<void> _onRefreshRequested(
    DashboardRefreshRequested event,
    Emitter<DashboardState> emit,
  ) async {
    final gen = _generation;
    try {
      final snapshot = await _runTrackedRefresh(gen);
      if (isClosed || gen != _generation) {
        return;
      }
      _ensureSubscription(gen);
      emit(
        state.copyWith(
          status: DashboardStatus.ready,
          snapshot: snapshot,
          clearError: true,
        ),
      );
    } on AppFailure catch (failure) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(state.copyWith(errorMessage: 'Unable to refresh dashboard.'));
    }
  }

  Future<void> _onTopUpSimulated(
    DashboardTopUpSimulated event,
    Emitter<DashboardState> emit,
  ) async {
    final gen = _generation;
    try {
      await _dashboardRepository.simulateTopUp(event.amount);
      if (!isClosed && gen == _generation && _hasStaleInFlightRefresh) {
        add(const DashboardRefreshRequested());
      }
    } on AppFailure catch (failure) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(state.copyWith(errorMessage: 'Unable to process demo top-up.'));
    }
  }

  void _onBalanceVisibilityToggled(
    DashboardBalanceVisibilityToggled event,
    Emitter<DashboardState> emit,
  ) {
    emit(state.copyWith(balanceHidden: !state.balanceHidden));
  }

  Future<void> _onCleared(
    DashboardCleared event,
    Emitter<DashboardState> emit,
  ) async {
    _generation++;
    _activeUserId = null;
    await _subscription?.cancel();
    _subscription = null;
    emit(const DashboardState());
  }

  @override
  Future<void> close() async {
    _generation++;
    _activeUserId = null;
    await _subscription?.cancel();
    _subscription = null;
    await super.close();
  }
}
