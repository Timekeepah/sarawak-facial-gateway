import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as fake;
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, User, Session;

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 2
  test('auth refresh finishing after sign-out must not restore A', () async {
    final client = Client(), auth = Auth();
    late http.Request captured;
    final pending = Completer<http.Response>(), started = Completer<void>();
    final fakeDb = SupabaseClient(
      'https://demo.invalid',
      'fixture',
      httpClient: fake.MockClient((request) async {
        captured = request;
        started.complete();
        return pending.future;
      }),
    );
    addTearDown(fakeDb.dispose);
    User? current = const User(
      id: 'A',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01T00:00:00Z',
    );
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenAnswer((_) => current);
    when(() => auth.signOut()).thenAnswer((_) async {
      current = null;
    });
    when(() => client.from('profiles'))
        .thenAnswer((_) => fakeDb.from('profiles'));
    final repo = SupabaseAuthRepository(client: client);
    addTearDown(repo.dispose);
    final lateResult = repo.refreshUser();
    await started.future;
    await repo.signOut();
    expect(await repo.currentUser(), isNull);
    pending.complete(
      http.Response(
        '{"id":"A","profile_state":"active","full_name":"A"}',
        200,
        request: captured,
        headers: {'content-type': 'application/json'},
      ),
    );
    await lateResult;
    expect((await repo.currentUser())?.id, isNull);
  });
  // Finding 2
  for (final expired in [false, true]) {
    test(expired ? 'expired session cannot open offline cached profile' : 'logout failure after SDK clears current user must close local access', () async {
      final db = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.upsertCachedProfile({
        'user_id': 'A',
        'display_name': 'A',
        'email': '',
        'ic_number': '',
        'ic_number_masked': '',
        'profile_state': 'active',
        'enrolment_status': 'ENROLMENT_COMPLETED',
        'updated_at': '2026-01-01T00:00:00Z',
      });
      final client = Client(), auth = Auth();
      Session? session = Session(
        accessToken: 'fixture',
        tokenType: 'bearer',
        user: const User(
          id: 'A',
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        ),
      )..expiresAt = expired ? 1 : 4102444800;
      expect(session.isExpired, expired);
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentSession).thenAnswer((_) => session);
      when(() => auth.currentUser).thenAnswer((_) => session?.user);
      when(() => client.from('profiles'))
          .thenThrow(TimeoutException('offline'));
      when(() => auth.signOut()).thenAnswer((_) async {
        session = null;
        if (!expired) throw TimeoutException('offline logout');
      });
      final repo = SupabaseAuthRepository(client: client, localDb: db);
      addTearDown(repo.dispose);
      final restored = await repo.restoreSession();
      if (!expired) {
        expect(restored?.id, 'A');
        try {
          await repo.signOut();
        } on TimeoutException {
          /* remote session unavailable */
        }
        expect(auth.currentUser, isNull);
      }
      expect((await repo.currentUser())?.id, isNull);
    });
  }
}
