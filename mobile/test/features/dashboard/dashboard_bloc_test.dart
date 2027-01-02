import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_state.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';

void main() {
  group('DashboardBloc', () {
    late FakeDashboardRepository repository;

    setUp(() {
      repository = FakeDashboardRepository();
    });

    tearDown(() {
      repository.dispose();
    });

    blocTest<DashboardBloc, DashboardState>(
      'loads initial snapshot and reacts to simulated top-up stream updates',
      build: () => DashboardBloc(dashboardRepository: repository),
      act: (bloc) async {
        bloc.add(const DashboardSubscriptionRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const DashboardTopUpSimulated(amount: 20));
        await Future<void>.delayed(Duration.zero);
      },
      verify: (bloc) {
        final snapshot = bloc.state.snapshot;
        expect(bloc.state.status, DashboardStatus.ready);
        expect(snapshot, isNotNull);
        expect(snapshot!.wallet.availableBalance, closeTo(265.50, 0.001));
        expect(snapshot.recentActivity.first.title, 'Demo Top-Up');
      },
    );

    blocTest<DashboardBloc, DashboardState>(
      'toggles balance visibility state',
      build: () => DashboardBloc(dashboardRepository: repository),
      act: (bloc) => bloc.add(const DashboardBalanceVisibilityToggled()),
      expect: () => const [DashboardState(balanceHidden: true)],
    );
  });
}
