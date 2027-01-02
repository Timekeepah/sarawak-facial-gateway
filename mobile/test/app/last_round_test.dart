import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as fake;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthChangeEvent,
        AuthState,
        GoTrueClient,
        Session,
        SupabaseClient,
        User;

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockReceiptRemote extends Mock implements ReceiptRemoteDataSource {}

class _MockKioskRepo extends Mock implements KioskRepository {}

Session _makeSession(String userId) => Session(
  accessToken: 'fixture-token',
  tokenType: 'bearer',
  expiresIn: 3600,
  user: User(
    id: userId,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

ReceiptRecord _sampleReceipt(String userId, {String id = 'tx-1'}) =>
    ReceiptRecord(
      id: id,
      userId: userId,
      reference: 'REF-$id',
      type: 'purchase',
      merchantName: 'Demo Kiosk',
      amountMyr: 5,
      balanceAfter: 10,
      status: 'completed',
      issuedAt: DateTime.utc(2026, 1, 1),
      isCachedOffline: false,
    );

class _HangingAliceDashboardRepo implements DashboardRepository {
  final _controller = StreamController<DashboardSnapshot>.broadcast();
  final aliceHang = Completer<DashboardSnapshot>();
  String? currentUserId = 'alice';

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    if (currentUserId == 'alice') {
      return aliceHang.future;
    }
    return const DashboardSnapshot(
      greetingName: 'Bob',
      wallet: WalletSummary(
        currency: 'MYR',
        availableBalance: 20,
        familyMemberCount: 0,
      ),
      recentActivity: [],
    );
  }

  void pushLiveUpdate(DashboardSnapshot snap) {
    _controller.add(snap);
  }

  @override
  Future<void> simulateTopUp(double amount) async {}

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test(
    'Item 1: concurrent top-up is rejected and does not clear first key',
    () async {
      final firstCompleter = Completer<http.Response>();
      final calls = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://example.invalid',
        'fixture',
        httpClient: fake.MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          calls.add(body);
          if (calls.length == 1) {
            return firstCompleter.future;
          }
          return http.Response(
            '{"message":"unexpected second call"}',
            400,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final repo = SupabaseDashboardRepository(client: client);
      addTearDown(repo.dispose);

      final first = repo.simulateTopUp(20);
      await pumpEventQueue();
      expect(calls.length, 1);

      String? secondCode;
      try {
        await repo.simulateTopUp(10);
      } on AppFailure catch (e) {
        secondCode = e.code;
      }
      expect(secondCode, 'topup_in_progress');
      expect(calls.length, 1);

      // Lose the first response (502); retry of 20 must reuse its key.
      firstCompleter.complete(
        http.Response(
          '<html>bad gateway</html>',
          502,
          headers: {'content-type': 'text/html'},
        ),
      );
      await expectLater(
        first,
        throwsA(
          isA<AppFailure>().having(
            (e) => e.code,
            'code',
            'topup_unknown_outcome',
          ),
        ),
      );

      final retryFuture = repo.simulateTopUp(20);
      await expectLater(retryFuture, throwsA(isA<AppFailure>()));
      expect(calls.length, 2);
      expect(calls[1]['p_idempotency_key'], calls[0]['p_idempotency_key']);
    },
  );

  test('Item 2: library-initiated signedOut event cleans up SQLite even when _cachedUser is null', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.replaceReceiptsForUser('A', [_sampleReceipt('A').toDbRow()]);
    expect(await db.getReceiptsForUser('A'), hasLength(1));

    final client = _MockSupabaseClient();
    final auth = _MockGoTrueClient();
    final events = StreamController<AuthState>.broadcast();
    addTearDown(events.close);
    final session = _makeSession('A');
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(session.user);
    when(() => auth.currentSession).thenReturn(session);
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);

    final cleanedUsers = <String>[];
    final repo = SupabaseAuthRepository(
      client: client,
      localDb: db,
      onSignOutCleanup: (userId) async {
        cleanedUsers.add(userId);
      },
    );
    addTearDown(repo.dispose);

    events.add(const AuthState(AuthChangeEvent.signedOut, null));
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    events.add(const AuthState(AuthChangeEvent.signedOut, null));
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(cleanedUsers, ['A']);
    expect(await db.getReceiptsForUser('A'), isEmpty);
  });

  test('Item 3: signOut deletes local data immediately even when remote signOut hangs', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.replaceReceiptsForUser('A', [_sampleReceipt('A').toDbRow()]);

    final client = _MockSupabaseClient();
    final auth = _MockGoTrueClient();
    final events = StreamController<AuthState>.broadcast();
    addTearDown(events.close);
    final session = _makeSession('A');
    final remoteHang = Completer<void>();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(session.user);
    when(() => auth.currentSession).thenReturn(session);
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);
    when(() => auth.signOut()).thenAnswer((_) => remoteHang.future);

    final repo = SupabaseAuthRepository(client: client, localDb: db);
    addTearDown(repo.dispose);

    final signOutFuture = repo.signOut();
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(await db.getReceiptsForUser('A'), isEmpty);
    remoteHang.complete();
    await signOutFuture;
  });

  test('Item 4: SQLite replacement and alert insert honour transactional shouldWrite check', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final remote = _MockReceiptRemote();
    final delayed = Completer<List<ReceiptRecord>>();
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) => delayed.future);

    String? currentUser = 'A';
    final cache = CachingReceiptRepository(
      remoteDataSource: remote,
      localDb: db,
      currentUserIdProvider: () => currentUser,
    );
    final notifRepo = SqliteNotificationRepository(
      localDb: db,
      currentUserIdProvider: () => currentUser,
    );

    final loadFuture = cache.loadReceipts(userId: 'A');
    await pumpEventQueue();
    currentUser = null;
    await db.deleteAllDataForUser('A');
    delayed.complete([_sampleReceipt('A')]);
    await loadFuture;
    expect(await db.getReceiptsForUser('A'), isEmpty);

    await notifRepo.recordAlert(
      userId: 'A',
      id: 'alert-late',
      title: 'Late',
      body: 'Should not save',
      createdAt: DateTime.utc(2026),
    );
    expect(await db.getAlertsForUser('A'), isEmpty);
  });

  test(
    'Item 5: hanging Alice refresh does not block live Bob stream updates',
    () async {
      final repo = _HangingAliceDashboardRepo();
      final bloc = DashboardBloc(dashboardRepository: repo);
      addTearDown(() async {
        await bloc.close();
        repo.dispose();
      });

      bloc.add(const DashboardSubscriptionRequested());
      await pumpEventQueue();

      repo.currentUserId = 'bob';
      bloc.add(const DashboardSubscriptionRequested());
      await pumpEventQueue();
      expect(bloc.state.snapshot?.wallet.availableBalance, 20);

      repo.pushLiveUpdate(
        const DashboardSnapshot(
          greetingName: 'Bob',
          wallet: WalletSummary(
            currency: 'MYR',
            availableBalance: 75,
            familyMemberCount: 0,
          ),
          recentActivity: [],
        ),
      );
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.snapshot?.wallet.availableBalance, 75);
    },
  );

  test(
    'Item 6: KioskCubit ignores an older empty response after a newer good one',
    () async {
      final repo = _MockKioskRepo();
      final first = Completer<List<KioskLocation>>();
      var calls = 0;
      when(() => repo.listKiosks()).thenAnswer((_) {
        calls++;
        if (calls == 1) return first.future;
        return Future.value(const [
          KioskLocation(
            id: 'k1',
            name: 'Waterfront',
            area: 'Kuching',
            latitude: 1.5,
            longitude: 110.3,
            isActive: true,
          ),
        ]);
      });

      final cubit = KioskCubit(
        kioskRepository: repo,
        locationService: FakeLocationService(),
      );
      addTearDown(cubit.close);

      final load1 = cubit.loadKiosks(latitude: 1.5, longitude: 110.3);
      await pumpEventQueue();
      await cubit.loadKiosks(latitude: 1.5, longitude: 110.3);
      expect(cubit.state.kiosks, hasLength(1));

      first.complete(const []);
      await load1;
      expect(cubit.state.kiosks, hasLength(1));
    },
  );

  test('Item 7: face API enforces HTTPS-only on port 443 and refuses http:// before reading token', () async {
    const httpConfig = AppConfig(
      supabaseUrl: 'https://example.invalid',
      supabasePublishableKey: 'fixture',
      faceApiBaseUrl: 'http://example.invalid',
      environment: 'development',
    );
    expect(httpConfig.hasFaceApiConfig, isFalse);

    var tokenReads = 0;
    final api = BiometricApiClient(
      baseUrlResolver: () async => 'http://example.invalid',
      accessTokenResolver: () async {
        tokenReads++;
        return 'secret-token';
      },
      httpClient: fake.MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(api.close);

    await expectLater(
      () => api.startSession(BiometricPurpose.enrol),
      throwsA(isA<FaceScanException>()),
    );
    expect(tokenReads, 0);

    final resolver = FaceApiEndpointResolver(
      store: InMemoryServerAddressStore(
        initialOverride: 'https://approved.invalid:8443',
      ),
      defaultBaseUrl: 'https://approved.invalid',
      allowedOverrideHosts: const {'approved.invalid'},
      allowOverride: true,
    );
    expect(await resolver.resolve(), 'https://approved.invalid');
  });

  test('Item 8: upgrading a v4 database clears legacy email and ic_number from cached_profiles', () async {
    final dir = await Directory.systemTemp.createTemp('sfg-v4-upgrade');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/sfg_receipts.db';
    final v4 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async {
          await db.execute('''
              CREATE TABLE cached_profiles (
                user_id TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                email TEXT NOT NULL,
                ic_number TEXT NOT NULL,
                ic_number_masked TEXT NOT NULL,
                profile_state TEXT NOT NULL,
                enrolment_status TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
          await db.insert('cached_profiles', {
            'user_id': 'u1',
            'display_name': 'Alice',
            'email': 'alice@example.invalid',
            'ic_number': '010203040506',
            'ic_number_masked': '****-**-0506',
            'profile_state': 'active',
            'enrolment_status': 'enrolled',
            'updated_at': '2026-01-01T00:00:00Z',
          });
        },
      ),
    );
    await v4.close();

    final upgraded = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: path,
    );
    addTearDown(upgraded.close);
    final row = await upgraded.getCachedProfile('u1');
    expect(row?['email'], '');
    expect(row?['ic_number'], '');
  });

  test('Addition 3: refreshUser cleans local SQLite data when currentUser is already empty', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.replaceReceiptsForUser('A', [_sampleReceipt('A').toDbRow()]);
    expect(await db.getReceiptsForUser('A'), hasLength(1));

    final client = _MockSupabaseClient();
    final auth = _MockGoTrueClient();
    final events = StreamController<AuthState>.broadcast();
    addTearDown(events.close);
    final session = _makeSession('A');
    User? currentUser = session.user;
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenAnswer((_) => currentUser);
    when(() => auth.currentSession).thenReturn(session);
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);

    final repo = SupabaseAuthRepository(client: client, localDb: db);
    addTearDown(repo.dispose);
    // Simulate session already known via currentSession/_lastKnownUserId before sign-out.
    currentUser = null;
    expect(await repo.refreshUser(), isNull);
    expect(await db.getReceiptsForUser('A'), isEmpty);
  });

  test('Addition 4: unknown top-up key is kept per user and amount across other amounts', () async {
    final calls = <Map<String, Object?>>[];
    final client = SupabaseClient(
      'https://example.invalid',
      'fixture-anon-key',
      httpClient: fake.MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        calls.add(body);
        if (body['p_amount'] == 10 && calls.length == 1) {
          return http.Response(
            '<html>bad gateway</html>',
            502,
            headers: {'content-type': 'text/html'},
          );
        }
        return http.Response(
          jsonEncode({'message': 'declined', 'code': 'P0001'}),
          400,
          headers: {'content-type': 'application/json'},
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
    final repo = SupabaseDashboardRepository(client: client);
    addTearDown(repo.dispose);

    await expectLater(repo.simulateTopUp(10), throwsA(isA<AppFailure>()));
    await expectLater(repo.simulateTopUp(20), throwsA(isA<AppFailure>()));
    await expectLater(repo.simulateTopUp(10), throwsA(isA<AppFailure>()));

    expect(calls, hasLength(3));
    expect(calls[1]['p_idempotency_key'], isNot(calls[0]['p_idempotency_key']));
    expect(calls[2]['p_idempotency_key'], calls[0]['p_idempotency_key']);
  });

  test(
    'concurrent loadReceipts calls for the same login both return rows',
    () async {
      final db = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      final remote = _MockReceiptRemote();
      final first = Completer<List<ReceiptRecord>>();
      final second = Completer<List<ReceiptRecord>>();
      var calls = 0;
      when(() => remote.fetchReceiptsForUser('A')).thenAnswer((_) {
        calls++;
        return calls == 1 ? first.future : second.future;
      });

      final cache = CachingReceiptRepository(
        remoteDataSource: remote,
        localDb: db,
        currentUserIdProvider: () => 'A',
      );

      final load1 = cache.loadReceipts(userId: 'A');
      final load2 = cache.loadReceipts(userId: 'A');
      first.complete([_sampleReceipt('A', id: 'tx-1')]);
      second.complete([_sampleReceipt('A', id: 'tx-2')]);

      final res1 = await load1;
      final res2 = await load2;

      expect(res1.isOffline, isFalse);
      expect(res2.isOffline, isFalse);
      expect(res1.receipts.map((r) => r.id), ['tx-1']);
      expect(res2.receipts.map((r) => r.id), ['tx-2']);
    },
  );

  testWidgets(
    'Item 3: payment alert refreshes Home balance and Receipts automatically',
    (tester) async {
      tester.view.physicalSize = const Size(411, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const user = AuthUser(
        id: 'u-alert',
        displayName: 'Demo Citizen',
        icNumber: '900101135555',
        icNumberMasked: '••••••-••-5555',
        email: 'demo@example.invalid',
        accountState: AccountState.active,
      );
      final dashRepo = _MutableDashboardRepo(balance: 100.0);
      final receiptRepo = _MutableReceiptRepo();
      final notifService = FakeLocalNotificationService();
      final deps = AppDependencies(
        config: const AppConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          faceApiBaseUrl: '',
          environment: 'test',
        ),
        authRepository: FakeAuthRepository(initialUser: user),
        faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
        dashboardRepository: dashRepo,
        kioskRepository: FakeKioskRepository(),
        locationService: FakeLocationService(),
        profileRepository: FakeProfileRepository(),
        mediaPickerService: FakeMediaPickerService(),
        receiptRepository: receiptRepo,
        notificationRepository: FakeNotificationRepository(),
        localNotificationService: notifService,
        serverAddressStore: InMemoryServerAddressStore(),
      );

      await tester.pumpWidget(
        SfgApp(
          dependencies: deps,
          enableNotificationPoller: true,
          pollInterval: const Duration(milliseconds: 50),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('MYR 100.00'), findsOneWidget);

      // Simulate a completed kiosk payment on the server.
      dashRepo.balance = 85.5;
      receiptRepo.records = [_sampleReceipt('u-alert', id: 'tx-kiosk-1')];

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await tester.pumpAndSettle();

      expect(notifService.shown, isNotEmpty);
      expect(find.text('MYR 85.50'), findsOneWidget);

      await tester.tap(find.text('Receipts').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('receipt_item_tx-kiosk-1')), findsOneWidget);
    },
  );
}

class _MutableDashboardRepo implements DashboardRepository {
  _MutableDashboardRepo({required this.balance});

  double balance;
  final StreamController<DashboardSnapshot> _controller =
      StreamController<DashboardSnapshot>.broadcast();

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    return DashboardSnapshot(
      userId: 'u-alert',
      greetingName: 'Demo',
      wallet: WalletSummary(
        currency: 'MYR',
        availableBalance: balance,
        familyMemberCount: 0,
      ),
      recentActivity: const [],
    );
  }

  @override
  Future<void> simulateTopUp(double amount) async {}

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}

class _MutableReceiptRepo implements ReceiptRepository {
  List<ReceiptRecord> records = const [];

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(receipts: records, isOffline: false);

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => records;

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<void> syncReceipts({String? userId}) async {}
}
