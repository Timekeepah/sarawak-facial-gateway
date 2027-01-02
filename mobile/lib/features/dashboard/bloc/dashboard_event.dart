import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

sealed class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

final class DashboardSubscriptionRequested extends DashboardEvent {
  const DashboardSubscriptionRequested({this.userId});

  final String? userId;

  @override
  List<Object?> get props => [userId];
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

final class DashboardCleared extends DashboardEvent {
  const DashboardCleared();
}

final class DashboardSnapshotReceived extends DashboardEvent {
  const DashboardSnapshotReceived(this.snapshot, {this.generation});

  final DashboardSnapshot snapshot;
  final int? generation;

  @override
  List<Object?> get props => [snapshot, generation];
}

final class DashboardStreamErrored extends DashboardEvent {
  const DashboardStreamErrored({this.generation});

  final int? generation;

  @override
  List<Object?> get props => [generation];
}
