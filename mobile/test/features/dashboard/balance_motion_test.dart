import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/dashboard/presentation/widgets/animated_activity_tile.dart';

class _ScriptedDashboardRepo implements DashboardRepository {
  final StreamController<DashboardSnapshot> _controller =
      StreamController<DashboardSnapshot>.broadcast();

  DashboardSnapshot current = DashboardSnapshot(
    greetingName: 'Alep',
    wallet: const WalletSummary(
      currency: 'MYR',
      availableBalance: 48.50,
      familyMemberCount: 0,
    ),
    recentActivity: [
      DashboardActivityItem(
        id: 'act-1',
        title: 'Kuching Cafe',
        amount: 6.00,
        isCredit: false,
        occurredAt: DateTime(2027, 1, 1, 9, 0),
      ),
    ],
  );

  void emitNext(DashboardSnapshot snapshot) {
    current = snapshot;
    _controller.add(snapshot);
  }

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    _controller.add(current);
    return current;
  }

  @override
  Future<void> simulateTopUp(double amount) async {}

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}

DashboardSnapshot _afterPayment() => DashboardSnapshot(
  greetingName: 'Alep',
  wallet: const WalletSummary(
    currency: 'MYR',
    availableBalance: 42.00,
    familyMemberCount: 0,
  ),
  recentActivity: [
    DashboardActivityItem(
      id: 'act-2',
      title: 'Waterfront Kiosk',
      amount: 6.50,
      isCredit: false,
      occurredAt: DateTime(2027, 1, 1, 10, 0),
    ),
    DashboardActivityItem(
      id: 'act-1',
      title: 'Kuching Cafe',
      amount: 6.00,
      isCredit: false,
      occurredAt: DateTime(2027, 1, 1, 9, 0),
    ),
  ],
);

void main() {
  testWidgets(
    'Balance motion ON: initial load and hide toggle stay static; real change rolls digits with single semantic label and grows new row',
    (tester) async {
      final repo = _ScriptedDashboardRepo();
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(() {
        bloc.close();
        repo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<DashboardBloc>.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // First load renders plain Text, no roll.
      expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);
      expect(find.byKey(const Key('dashboard_balance_rolling')), findsNothing);
      expect(find.text('MYR 48.50'), findsOneWidget);

      // Hide & show balance does NOT roll.
      await tester.tap(find.byTooltip('Hide balance'));
      await tester.pump();
      expect(find.byKey(const Key('dashboard_balance_rolling')), findsNothing);
      expect(find.text('MYR ••••••'), findsOneWidget);

      await tester.tap(find.byTooltip('Show balance'));
      await tester.pump();
      expect(find.byKey(const Key('dashboard_balance_rolling')), findsNothing);
      expect(find.text('MYR 48.50'), findsOneWidget);

      // Genuine balance change + new activity row triggers roll & grow.
      repo.emitNext(_afterPayment());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final rollingFinder = find.byKey(const Key('dashboard_balance_rolling'));
      expect(rollingFinder, findsOneWidget);
      final semantics = tester.widget<Semantics>(
        find
            .ancestor(of: rollingFinder, matching: find.byType(Semantics))
            .first,
      );
      expect(semantics.properties.label, 'MYR 42.00');

      final sizeTransition = tester.widget<SizeTransition>(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is AnimatedActivityTile &&
                w.key == const ValueKey('activity_act-2'),
          ),
          matching: find.byType(SizeTransition),
        ),
      );
      expect(sizeTransition.sizeFactor.value, greaterThan(0.0));
      expect(sizeTransition.sizeFactor.value, lessThan(1.0));

      // Settles cleanly back to the exact Text with dashboard_balance_text key.
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dashboard_balance_rolling')), findsNothing);
      expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);
      expect(find.text('MYR 42.00'), findsOneWidget);
      expect(find.text('Waterfront Kiosk'), findsOneWidget);
    },
  );

  testWidgets(
    'Balance motion OFF (disableAnimations: true): real change updates immediately with no rolling widget or SizeTransition',
    (tester) async {
      final repo = _ScriptedDashboardRepo();
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(() {
        bloc.close();
        repo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<DashboardBloc>.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      repo.emitNext(_afterPayment());
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('dashboard_balance_rolling')), findsNothing);
      expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);
      expect(find.text('MYR 42.00'), findsOneWidget);
      expect(find.byType(SizeTransition), findsNothing);
      expect(find.text('Waterfront Kiosk'), findsOneWidget);
    },
  );
}
