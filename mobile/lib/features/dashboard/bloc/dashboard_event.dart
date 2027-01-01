import 'package:equatable/equatable.dart';

sealed class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

final class DashboardSubscriptionRequested extends DashboardEvent {
  const DashboardSubscriptionRequested();
}

final class DashboardRefreshRequested extends DashboardEvent {
  const DashboardRefreshRequested();
}

final class DashboardTopUpSimulated extends DashboardEvent {
  const DashboardTopUpSimulated({required this.amount});

  final double amount;

  @override
  List<Object?> get props => [amount];
}

final class DashboardBalanceVisibilityToggled extends DashboardEvent {
  const DashboardBalanceVisibilityToggled();
}
