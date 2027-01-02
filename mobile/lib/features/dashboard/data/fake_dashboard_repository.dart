import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

/// In-memory reactive implementation of [DashboardRepository] with synthetic data.
class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository()
    : _snapshot = DashboardSnapshot(
        greetingName: 'Demo',
        wallet: const WalletSummary(
          currency: 'MYR',
          availableBalance: 245.50,
          familyMemberCount: 2,
        ),
        recentActivity: [
          DashboardActivityItem(
            id: 'rcp-001',
            title: 'Demo Waterfront Kiosk',
            amount: 14.50,
            isCredit: false,
            occurredAt: DateTime(2027, 1, 1, 9, 15),
          ),
          DashboardActivityItem(
            id: 'rcp-002',
            title: 'Demo Samarahan Hub Kiosk',
            amount: 40.00,
            isCredit: false,
            occurredAt: DateTime(2026, 12, 31, 17, 40),
          ),
          DashboardActivityItem(
            id: 'rcp-003',
            title: 'Wallet Top-Up',
            amount: 300.00,
            isCredit: true,
            occurredAt: DateTime(2026, 12, 30, 14, 5),
          ),
        ],
      );

  final StreamController<DashboardSnapshot> _controller =
      StreamController<DashboardSnapshot>.broadcast();
  DashboardSnapshot _snapshot;
  int _counter = 4;

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    _controller.add(_snapshot);
    return _snapshot;
  }

  @override
  Future<void> simulateTopUp(double amount) async {
    if (amount <= 0) {
      throw const AppFailure(
        'Top-up amount must be greater than zero.',
        code: 'invalid_amount',
      );
    }

    final updatedActivity = [
      DashboardActivityItem(
        id: 'act-${_counter++}',
        title: 'Demo Top-Up',
        amount: amount,
        isCredit: true,
        occurredAt: DateTime.now(),
      ),
      ..._snapshot.recentActivity,
    ];

    _snapshot = DashboardSnapshot(
      greetingName: _snapshot.greetingName,
      wallet: WalletSummary(
        currency: _snapshot.wallet.currency,
        availableBalance: _snapshot.wallet.availableBalance + amount,
        familyMemberCount: _snapshot.wallet.familyMemberCount,
      ),
      recentActivity: updatedActivity,
    );
    _controller.add(_snapshot);
  }

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}
