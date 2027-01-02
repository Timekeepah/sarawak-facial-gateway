import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('2 SDK signs out independently and clears durable user data', () async {
    final d = tempdb();
    final c = client(
      (r) async =>
          ok(r, {'id': 'A', 'profile_state': 'active', 'full_name': 'Demo'}),
    );
    await c.auth.setInitialSession(session('A'));
    final repo = SupabaseAuthRepository(client: c, localDb: d);
    addTearDown(repo.dispose);
    expect((await repo.restoreSession())?.id, 'A');
    await d.replaceReceiptsForUser('A', [receipt('A').toDbRow()]);
    await c.auth.signOut();
    // SDK listeners can finish asynchronously after signOut returns.
    final timer = Stopwatch()..start();
    while (timer.elapsed < const Duration(seconds: 2)) {
      if ((await d.getReceiptsForUser('A')).isEmpty &&
          await d.getCachedProfile('A') == null) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(await repo.currentUser(), isNull);
    expect(
      [
        (await d.getReceiptsForUser('A')).length,
        await d.getCachedProfile('A') != null,
      ],
      [0, false],
    );
  });
}
