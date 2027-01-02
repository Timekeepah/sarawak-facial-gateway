import 'package:equatable/equatable.dart';

class WalletSummary extends Equatable {
  const WalletSummary({
    required this.currency,
    required this.availableBalance,
    required this.familyMemberCount,
  });

  final String currency;
  final double availableBalance;
  final int familyMemberCount;

  @override
  List<Object?> get props => [currency, availableBalance, familyMemberCount];
}

class DashboardActivityItem extends Equatable {
  const DashboardActivityItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isCredit,
    required this.occurredAt,
    this.status = 'completed',
  });

  final String id;
  final String title;
  final double amount;
  final bool isCredit;
  final DateTime occurredAt;
  final String status;

  bool get isCompleted => status.trim().toLowerCase() == 'completed';

  @override
  List<Object?> get props => [id, title, amount, isCredit, occurredAt, status];
}

class DashboardSnapshot extends Equatable {
  const DashboardSnapshot({
    required this.greetingName,
    required this.wallet,
    required this.recentActivity,
    this.userId,
  });

  final String greetingName;
  final WalletSummary wallet;
  final List<DashboardActivityItem> recentActivity;
  final String? userId;

  @override
  List<Object?> get props => [greetingName, wallet, recentActivity, userId];
}

/// Reactive data-source contract for the citizen home dashboard.
abstract interface class DashboardRepository {
  /// Emits dashboard snapshots whenever underlying data changes.
  Stream<DashboardSnapshot> watchDashboard();

  /// Fetches the latest dashboard snapshot on demand.
  Future<DashboardSnapshot> refresh();

  /// Records a synthetic top-up in fake mode (replaced by server RPC later).
  Future<void> simulateTopUp(double amount);

  /// Releases any internal stream controllers or subscriptions.
  void dispose();
}
