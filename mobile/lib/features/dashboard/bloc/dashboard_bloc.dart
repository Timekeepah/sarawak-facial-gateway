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
  }

  final DashboardRepository _dashboardRepository;

  Future<void> _onSubscriptionRequested(
    DashboardSubscriptionRequested event,
    Emitter<DashboardState> emit,
  ) async {
    emit(state.copyWith(status: DashboardStatus.loading, clearError: true));
    try {
      final initial = await _dashboardRepository.refresh();
      emit(
        state.copyWith(
          status: DashboardStatus.ready,
          snapshot: initial,
          clearError: true,
        ),
      );
    } on AppFailure catch (failure) {
      emit(
        state.copyWith(
          status: DashboardStatus.failure,
          errorMessage: failure.message,
        ),
      );
      return;
    } catch (_) {
      emit(
        state.copyWith(
          status: DashboardStatus.failure,
          errorMessage: 'Unable to load dashboard right now.',
        ),
      );
      return;
    }

    await emit.forEach<DashboardSnapshot>(
      _dashboardRepository.watchDashboard(),
      onData: (snapshot) => state.copyWith(
        status: DashboardStatus.ready,
        snapshot: snapshot,
        clearError: true,
      ),
      onError: (_, _) => state.copyWith(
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
      emit(
        state.copyWith(
          status: DashboardStatus.ready,
          snapshot: snapshot,
          clearError: true,
        ),
      );
    } on AppFailure catch (failure) {
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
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
      emit(state.copyWith(errorMessage: failure.message));
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Unable to process demo top-up.'));
    }
  }

  void _onBalanceVisibilityToggled(
    DashboardBalanceVisibilityToggled event,
    Emitter<DashboardState> emit,
  ) {
    emit(state.copyWith(balanceHidden: !state.balanceHidden));
  }
}
