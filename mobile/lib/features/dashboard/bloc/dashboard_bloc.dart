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

  Future<void> _onSubscriptionRequested(
    DashboardSubscriptionRequested event,
    Emitter<DashboardState> emit,
  ) async {
    await _subscription?.cancel();
    _subscription = null;
    emit(const DashboardState(status: DashboardStatus.loading));
    try {
      final initial = await _dashboardRepository.refresh();
      if (isClosed) {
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
      if (isClosed) {
        return;
      }
      emit(
        DashboardState(
          status: DashboardStatus.failure,
          errorMessage: failure.message,
        ),
      );
      return;
    } catch (_) {
      if (isClosed) {
        return;
      }
      emit(
        const DashboardState(
          status: DashboardStatus.failure,
          errorMessage: 'Unable to load dashboard right now.',
        ),
      );
      return;
    }

    _subscription = _dashboardRepository.watchDashboard().listen(
      (snapshot) {
        if (!isClosed) {
          add(DashboardSnapshotReceived(snapshot));
        }
      },
      onError: (_, _) {
        if (!isClosed) {
          add(const DashboardStreamErrored());
        }
      },
    );
  }

  void _onSnapshotReceived(
    DashboardSnapshotReceived event,
    Emitter<DashboardState> emit,
  ) {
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
    try {
      final snapshot = await _dashboardRepository.refresh();
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: DashboardStatus.ready,
          snapshot: snapshot,
          clearError: true,
        ),
      );
    } on AppFailure catch (failure) {
      if (isClosed) {
        return;
      }
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
      if (isClosed) {
        return;
      }
      emit(state.copyWith(errorMessage: 'Unable to refresh dashboard.'));
    }
  }

  Future<void> _onTopUpSimulated(
    DashboardTopUpSimulated event,
    Emitter<DashboardState> emit,
  ) async {
    try {
      await _dashboardRepository.simulateTopUp(event.amount);
    } on AppFailure catch (failure) {
      if (isClosed) {
        return;
      }
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
      if (isClosed) {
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
    await _subscription?.cancel();
    _subscription = null;
    emit(const DashboardState());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    await super.close();
  }
}
