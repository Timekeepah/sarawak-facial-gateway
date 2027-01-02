import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';

void main() {
  testWidgets(
    'F3: top up MYR 10 updates balance and recent activity without manual refresh',
    (WidgetTester tester) async {
      final repo = FakeDashboardRepository();
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(() {
        repo.dispose();
        bloc.close();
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

      expect(find.text('MYR 245.50'), findsOneWidget);
      expect(find.text('Demo Top-Up'), findsNothing);

      final topUpButton = find.byKey(const Key('dashboard_topup_button'));
      await tester.ensureVisible(topUpButton);
      await tester.pumpAndSettle();
      await tester.tap(topUpButton);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('topup_custom_field')), '10');
      await tester.pumpAndSettle();
      final confirmBtn = find.byKey(const Key('topup_confirm_button'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      expect(find.text('MYR 255.50'), findsOneWidget);
      expect(find.text('Demo Top-Up'), findsOneWidget);
    },
  );
}
