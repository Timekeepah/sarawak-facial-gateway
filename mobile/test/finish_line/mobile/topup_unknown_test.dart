import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as fake;
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final status in [502, 504]) {
    test(
      'Lead C: non-JSON HTTP $status leaves the same top-up safe to retry',
      () async {
        final keys = <String>[];
        // Leave response decoding to the actual PostgREST client.
        final client = SupabaseClient(
          'https://example.invalid',
          'fixture',
          httpClient: fake.MockClient((request) async {
            expect(request.url.pathSegments.last, 'sfg_user_topup_wallet');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['p_amount'], 10);
            keys.add(body['p_idempotency_key'] as String);
            return http.Response(
              '<html>Gateway error</html>',
              status,
              request: request,
              headers: {'content-type': 'text/html'},
            );
          }),
        );
        addTearDown(client.dispose);
        await client.auth.setInitialSession(
          jsonEncode({
            'access_token': 'fixture',
            'token_type': 'bearer',
            'user': {
              'id': 'A',
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, dynamic>{},
              'user_metadata': <String, dynamic>{},
            },
          }),
        );
        expect(client.auth.currentUser?.id, 'A');
        final repo = SupabaseDashboardRepository(client: client);
        addTearDown(repo.dispose);
        final errors = <String?>[];
        for (var attempt = 0; attempt < 2; attempt++) {
          final before = keys.length;
          try {
            await repo.simulateTopUp(10);
          } on AppFailure catch (e) {
            errors.add(e.code);
          }
          expect(keys.length, greaterThan(before));
        }
        expect(keys.first, isNotEmpty);
        expect(
          [keys.toSet().length, errors],
          [
            1,
            ['topup_unknown_outcome', 'topup_unknown_outcome'],
          ],
          reason:
              'A gateway error does not prove that the wallet write failed.',
        );
      },
    );
  }
}
