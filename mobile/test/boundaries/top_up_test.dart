import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart' as fake;
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 7
  test(
    'a retry after a lost top-up response should reuse the intent ID',
    () async {
      final keys = <String>[];
      final fakeDb = SupabaseClient(
        'https://demo.invalid',
        'fixture',
        httpClient: fake.MockClient((request) async {
          keys.add(
            (jsonDecode(request.body)
                    as Map<String, Object?>)['p_idempotency_key']
                as String,
          );
          throw TimeoutException('missing reply');
        }),
      );
      addTearDown(fakeDb.dispose);
      final repo = SupabaseDashboardRepository(client: fakeDb);
      for (var retry = 0; retry < 2; retry++) {
        try {
          await repo.simulateTopUp(10);
        } catch (_) {}
      }
      expect(keys.length, 2);
      expect(keys.toSet().length, 1);
    },
  );
}
