import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as fake;
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

class _Remote extends Mock implements ReceiptRemoteDataSource {}

const _user = User(
  id: 'A',
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);
Session _session({required bool expired}) => Session(
  accessToken: 'fixture',
  refreshToken: 'synthetic',
  tokenType: 'bearer',
  user: _user,
)..expiresAt = expired ? 1 : 4102444800;

final _receipt = ReceiptRecord(
  id: 'tx',
  userId: 'A',
  reference: 'synthetic',
  merchantName: 'Demo',
  amountMyr: 1,
  issuedAt: DateTime.utc(2026),
  status: 'completed',
  isCachedOffline: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late SfgLocalDb db;
  late _Client client;
  late _Auth auth;
  late StreamController<AuthState> events;
  Session? session;
  setUp(() {
    db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    client = _Client();
    auth = _Auth();
    events = StreamController<AuthState>.broadcast(sync: true);
    addTearDown(events.close);
    session = _session(expired: false);
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentSession).thenAnswer((_) => session);
    when(() => auth.currentUser).thenAnswer((_) => session?.user);
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);
    when(() => auth.signOut()).thenAnswer((_) async {
      session = null;
    });
  });

  for (final online in [true, false]) {
    test(
      online ? 'Lead A: recover an expired access token with a valid refresh' : 'Lead A: offline expiry locks the account but preserves session and receipts',
      () async {
        // Model startup after setInitialSession, before background recovery has finished.
        session = _session(expired: true);
        expect(session!.isExpired, isTrue);
        await db.replaceReceiptsForUser('A', [_receipt.toDbRow()]);
        await db.upsertCachedProfile({
          'user_id': 'A',
          'display_name': 'Cached',
          'email': '',
          'ic_number': '',
          'ic_number_masked': '',
          'profile_state': 'active',
          'enrolment_status': 'ENROLMENT_COMPLETED',
          'updated_at': '2026-01-01T00:00:00Z',
        });
        final profiles = SupabaseClient(
          'https://example.invalid',
          'fixture',
          httpClient: fake.MockClient((request) async {
            if (!online) throw TimeoutException('offline');
            if (session?.isExpired != false) {
              return http.Response(
                '{"code":"PGRST301","message":"JWT expired"}',
                401,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              '{"id":"A","profile_state":"active","full_name":"Online"}',
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(profiles.dispose);
        when(() => client.from('profiles'))
            .thenAnswer((_) => profiles.from('profiles'));
        // Support both SDK recovery paths, including a refresh already in flight.
        Future<Session?> recover() async {
          if (session == null || !session!.isExpired) return session;
          if (!online) throw AuthRetryableFetchException(message: 'offline');
          return session = _session(expired: false);
        }

        when(() => auth.getSession()).thenAnswer((_) => recover());
        when(() => auth.refreshSession(any()))
            .thenAnswer((_) async => AuthResponse(session: await recover()));
        final repo = SupabaseAuthRepository(client: client, localDb: db);
        addTearDown(repo.dispose);
        expect(await db.getReceiptsForUser('A'), hasLength(1));
        final restored = await repo.restoreSession();
        final local = await repo.currentUser();
        final rows = await db.getReceiptsForUser('A');
        expect(
          [restored?.id, local?.id, session?.isExpired, rows.length],
          online ? ['A', 'A', false, 1] : [null, null, true, 1],
          reason: 'Restored user, accessible profile, token expiry and saved receipt count',
        );
      },
    );
  }

  test(
    'Lead B: an in-flight receipt cannot repopulate SQLite during logout',
    () async {
      final remote = _Remote();
      final response = Completer<List<ReceiptRecord>>();
      when(() => remote.fetchReceiptsForUser('A'))
          .thenAnswer((_) => response.future);
      final cache = CachingReceiptRepository(
        remoteDataSource: remote,
        localDb: db,
        currentUserIdProvider: () => client.auth.currentUser?.id,
      );
      final load = cache.loadReceipts();
      verify(() => remote.fetchReceiptsForUser('A')).called(1);
      final repo = SupabaseAuthRepository(
        client: client,
        localDb: db,
        onSignOutCleanup: (id) async {
          // The user asked to sign out. Deliver the outstanding reply while cleanup runs.
          response.complete([_receipt]);
          await load;
        },
      );
      addTearDown(repo.dispose);
      await repo.signOut();
      if (!response.isCompleted) response.complete([_receipt]);
      await load;
      expect(auth.currentUser, isNull);
      expect(
        await db.getReceiptsForUser('A'),
        isEmpty,
        reason: 'A late response survived sign-out.',
      );
    },
  );

  test('Lead D: handle a retryable auth stream error and keep observing sign-out', () async {
    final uncaught = <Object>[];
    late SupabaseAuthRepository repo;
    // Register the listener in an error zone so escaped errors are observable.
    runZonedGuarded(() {
      repo = SupabaseAuthRepository(client: client);
    }, (error, stack) => uncaught.add(error));
    addTearDown(repo.dispose);
    final changes = <Object?>[];
    final subscription = repo.watchSession().listen(changes.add);
    addTearDown(subscription.cancel);
    events.addError(AuthRetryableFetchException(message: 'offline'));
    await pumpEventQueue();
    expect(
      changes,
      isEmpty,
      reason: 'A temporary network error is not a sign-out.',
    );
    events.add(const AuthState(AuthChangeEvent.signedOut, null));
    await pumpEventQueue();
    expect(
      [uncaught.length, changes],
      [
        0,
        [null],
      ],
      reason: 'No uncaught stream error and one real sign-out.',
    );
  });
}
