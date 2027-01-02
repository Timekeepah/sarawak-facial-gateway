import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

class Dashboard extends Mock implements DashboardRepository {}

DashboardSnapshot balance(String id) => DashboardSnapshot(
  greetingName: id,
  wallet: WalletSummary(
    currency: 'MYR',
    availableBalance: id == 'A' ? 100 : 2,
    familyMemberCount: 0,
  ),
  recentActivity: const [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('1 a stalled A request must allow a B-only stream event', () async {
    final d = Dashboard(),
        lateA = Completer<DashboardSnapshot>(),
        bus = StreamController<DashboardSnapshot>.broadcast();
    var a = true;
    when(() => d.refresh())
        .thenAnswer((_) => a ? lateA.future : Future.value(balance('B')));
    when(() => d.watchDashboard()).thenAnswer((_) => bus.stream);
    final bloc = DashboardBloc(dashboardRepository: d);
    addTearDown(() async {
      lateA.complete(balance('A'));
      await pumpEventQueue();
      await bloc.close();
      await bus.close();
    });
    bloc.add(const DashboardSubscriptionRequested());
    await pumpEventQueue();
    bloc.add(const DashboardCleared());
    await pumpEventQueue();
    a = false;
    bloc.add(const DashboardSubscriptionRequested());
    await pumpEventQueue();
    expect(bloc.state.snapshot!.greetingName, 'B');
    bus.add(
      const DashboardSnapshot(
        greetingName: 'B',
        wallet: WalletSummary(
          currency: 'MYR',
          availableBalance: 12,
          familyMemberCount: 0,
        ),
        recentActivity: [],
      ),
    );
    await pumpEventQueue();
    expect(bloc.state.snapshot!.wallet.availableBalance, 12);
  });
}
