import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';

import 'fixtures.dart';

void main() {
  testWidgets(
    'F3 after Retry, a top-up updates Home without pulling to refresh',
    (tester) async {
      tester.view.physicalSize = const Size(410, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var offline = true;
      var balance = 50.0;
      var writes = 0;
      late SupabaseDashboardRepository repo;
      await tester.runAsync(() async {
        final sdk = client((request) async {
          switch (request.url.pathSegments.last) {
            case 'wallets':
              if (offline) throw StateError('Wallet unreachable');
              return ok(request, {
                'id': 'main',
                'balance': balance.toStringAsFixed(2),
                'currency': 'MYR',
              });
            case 'profiles':
              return ok(request, {'full_name': 'Demo'});
            case 'transactions':
              return ok(request, [
                if (writes > 0)
                  {
                    'id': 'credit',
                    'type': 'topup',
                    'status': 'completed',
                    'amount': '10.00',
                    'created_at': '2027-01-01T00:00:00Z',
                  },
              ]);
            case 'sfg_user_topup_wallet':
              writes++;
              balance +=
                  ((jsonDecode(request.body)
                              as Map<String, Object?>)['p_amount']
                          as num)
                      .toDouble();
              return ok(request, [
                {'transaction_id': 'credit', 'balance_after': balance},
              ]);
            default:
              throw StateError('Unexpected request');
          }
        });
        await sdk.auth.setInitialSession(session('A'));
        repo = SupabaseDashboardRepository(client: sdk);
      });
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested(userId: 'A'));
      addTearDown(() async {
        await bloc.close();
        repo.dispose();
      });
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      offline = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('MYR 50.00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('dashboard_topup_button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('topup_custom_field')), '10');
      await tester.pump();
      await tester.tap(find.byKey(const Key('topup_confirm_button')));
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(balance, 60);
      expect(
        find.text('MYR 60.00'),
        findsOneWidget,
        reason: 'The server credited MYR 10. Home must show the resulting balance after Retry.',
      );
      expect(find.text('Wallet Top-Up'), findsOneWidget);
    },
  );
}
