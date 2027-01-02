import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as fake;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, GoTrueClient, User;

class Client extends Mock implements SupabaseClient {}

class Auth extends Mock implements GoTrueClient {}

void main() {
  for (final status in ['failed', 'pending']) {
    testWidgets('Finding 3: a $status top-up must not look like a credit', (
      t,
    ) async {
      final client = Client(), auth = Auth();
      var fresh = false;
      var queriedActivity = false;
      late SupabaseClient real;
      await t.runAsync(() async {
        real = SupabaseClient(
          'https://example.invalid',
          'fixture',
          httpClient: fake.MockClient((req) async {
            final table = req.url.pathSegments.last;
            if (fresh && table == 'transactions') queriedActivity = true;
            final selection = (req.url.queryParameters['select'] ?? '*').split(
              ',',
            );
            final row =
                {
                  'id': 'tx',
                  'amount': '20.00',
                  'type': 'topup',
                  'status': status,
                  'created_at': '2027-01-01T00:00:00Z',
                }..removeWhere(
                  (s, _) => !selection.contains('*') && !selection.contains(s),
                );
            final matches =
                req.url.queryParameters['status'] == null ||
                req.url.queryParameters['status'] == 'eq.$status';
            final json = switch (table) {
              'profiles' => {'id': 'A', 'full_name': 'Demo'},
              'wallets' => {
                'id': 'wallet',
                'currency': 'MYR',
                'balance': '20.00',
              },
              'transactions' => [if (fresh && matches) row],
              _ => throw StateError('unexpected table'),
            };
            return http.Response(
              jsonEncode(json),
              200,
              request: req,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
      });
      addTearDown(real.dispose);
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(
        const User(
          id: 'A',
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        ),
      );
      for (final table in ['wallets', 'transactions', 'profiles']) {
        when(() => client.from(table)).thenAnswer((_) => real.from(table));
      }
      final repo = SupabaseDashboardRepository(client: client);
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(() async {
        await bloc.close();
        repo.dispose();
      });
      await t.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('MYR 20.00'), findsOneWidget);
      fresh = true;
      bloc.add(const DashboardRefreshRequested());
      await t.pump();
      await t.pump();

      final rolling = find
          .byKey(const Key('dashboard_balance_rolling'))
          .evaluate()
          .length;
      final growing = find
          .ancestor(
            of: find.text('+MYR 20.00'),
            matching: find.byType(SizeTransition),
          )
          .evaluate()
          .length;
      await t.pumpAndSettle();
      expect(
        queriedActivity,
        isTrue,
        reason: 'The refresh must request recent activity.',
      );
      final credits = find.text('+MYR 20.00').evaluate().length;

      expect(
        [rolling, growing, credits],
        [0, 0, 0],
        reason: 'The balance should stay still and no positive credit should appear.',
      );
    });
  }
}
