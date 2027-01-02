import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

enum DashboardStatus { initial, loading, ready, failure }

class DashboardState extends Equatable {
  const DashboardState({
    this.status = DashboardStatus.initial,
    this.snapshot,
    this.balanceHidden = false,
    this.errorMessage,
  });

  final DashboardStatus status;
  final DashboardSnapshot? snapshot;
  final bool balanceHidden;
  final String? errorMessage;

  DashboardState copyWith({
    DashboardStatus? status,
    DashboardSnapshot? snapshot,
    bool? balanceHidden,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DashboardState(
      status: status ?? this.status,
      snapshot: snapshot ?? this.snapshot,
      balanceHidden: balanceHidden ?? this.balanceHidden,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, snapshot, balanceHidden, errorMessage];
}
