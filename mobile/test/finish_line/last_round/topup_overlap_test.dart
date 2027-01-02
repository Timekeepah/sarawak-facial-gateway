import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('7 only one top-up may reach the server at a time', () async {
    final keys = <String>[];
    final started = Completer<void>(), release = Completer<void>();
    final c = client((r) async {
      final body = (jsonDecode(r.body) as Map<String, Object?>);
      if (body['p_amount'] == 10) {
        started.complete();
        await release.future;
        return http.Response(
          '{"message":"invalid_amount","code":"P0001"}',
          400,
          request: r,
          headers: {'content-type': 'application/json'},
        );
      }
      keys.add(body['p_idempotency_key'] as String);
      throw TimeoutException('missing response');
    });
    await c.auth.setInitialSession(session('A'));
    final d = SupabaseDashboardRepository(client: c);
    addTearDown(d.dispose);
    final first = expectLater(d.simulateTopUp(10), throwsA(anything));
    await started.future;

    final second = d
        .simulateTopUp(20)
        .then<void>((_) {}, onError: (Object _) {});
    await pumpEventQueue();
    final overlapping = keys.length;
    release.complete();
    await first;
    await second;
    // A refused concurrent tap may be resubmitted. A queued tap may have
    // run once the first operation ended. Both must preserve an uncertain ID.
    if (keys.isEmpty) {
      await expectLater(d.simulateTopUp(20), throwsA(anything));
    }
    await expectLater(d.simulateTopUp(20), throwsA(anything));
    expect(
      [overlapping, keys.length, keys.toSet().length],
      [0, 2, 1],
      reason: 'Expected no overlapping request, then one ID for both MYR 20 attempts.',
    );
  });
}
