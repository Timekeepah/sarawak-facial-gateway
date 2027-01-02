import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test(
    '2 local rows disappear while network sign-out is still pending',
    () async {
      final db = tempdb();
      final network = Completer<void>();
      final c = client((r) async {
        if (r.url.path.endsWith('/logout')) {
          await network.future;
          return ok(r, {});
        }
        return ok(r, {
          'id': 'A',
          'profile_state': 'active',
          'full_name': 'Demo',
        });
      });
      await c.auth.setInitialSession(session('A'));
      final repo = SupabaseAuthRepository(client: c, localDb: db);
      addTearDown(repo.dispose);
      expect((await repo.restoreSession())?.id, 'A');
      await db.replaceReceiptsForUser('A', [receipt('A').toDbRow()]);
      await SqliteNotificationRepository(
        localDb: db,
        currentUserIdProvider: () => 'A',
      ).recordAlert(
        userId: 'A',
        id: 'alert',
        title: 'Demo',
        body: 'Fixture',
        createdAt: DateTime.utc(2026),
      );
      Future<List<int>> remaining() async => [
        (await db.getReceiptsForUser('A')).length,
        (await db.getCachedProfile('A')) == null ? 0 : 1,
        (await db.getAlertsForUser('A')).length,
      ];
      expect(await remaining(), [1, 1, 1]);
      final pending = repo.signOut();
      try {
        final timer = Stopwatch()..start();
        var counts = await remaining();
        while (counts.any((n) => n != 0) &&
            timer.elapsed < const Duration(seconds: 2)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          counts = await remaining();
        }
        expect(
          counts,
          [0, 0, 0],
          reason: 'Receipts, profile and alerts must clear before a remote logout reply.',
        );
      } finally {
        network.complete();
        await pending;
      }
    },
  );
}
