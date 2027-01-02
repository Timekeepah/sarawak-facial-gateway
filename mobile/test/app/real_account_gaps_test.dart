import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/notification_permission_service.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../helpers/fake_tile_provider.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _OfflineRemoteReceipts implements ReceiptRemoteDataSource {
  @override
  Future<List<ReceiptRecord>> fetchReceiptsForUser(String userId) async {
    throw const SocketException('offline');
  }
}

class _MutableReceiptRepo implements ReceiptRepository {
  List<ReceiptRecord> items = [];
  int loadCount = 0;

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async =>
      null;

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => items;

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async {
    loadCount++;
    return ReceiptLoadResult(receipts: items, isOffline: false);
  }

  @override
  Future<void> syncReceipts({String? userId}) async {}
}

class _ThrowingLocalNotificationService implements LocalNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    throw StateError('Notification permission denied by OS');
  }

  @override
  Future<void> cancelAll() async {}
}

class _CountingFakeAuthRepository extends FakeAuthRepository {
  _CountingFakeAuthRepository({super.initialUser});

  int refreshCalls = 0;

  @override
  Future<AuthUser?> refreshUser() async {
    refreshCalls++;
    return super.refreshUser();
  }
}

Session _makeSession(String userId) {
  return Session(
    accessToken: 'fake-access-token',
    tokenType: 'bearer',
    user: User(
      id: userId,
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2027-01-01T00:00:00Z',
    ),
  );
}

Future<void> _pumpWithRealIo(WidgetTester tester, {int cycles = 8}) async {
  for (var i = 0; i < cycles; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  sqfliteFfiInit();

  const testConfig = AppConfig(
    supabaseUrl: 'https://example.invalid',
    supabasePublishableKey: 'public-test-key',
    faceApiBaseUrl: 'https://face.example.invalid',
    environment: 'test',
  );

  const activeUserA = AuthUser(
    id: 'user-a',
    displayName: 'Alice Demo',
    icNumber: '000000005001',
    icNumberMasked: '900101-**-5001',
    email: 'alice@example.invalid',
    accountState: AccountState.active,
  );

  group('Real-account gaps', () {
    testWidgets(
      'Gap 1: offline start keeps session and opens a saved receipt',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final localDb = SfgLocalDb(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        addTearDown(() async => tester.runAsync(localDb.close));

        await tester.runAsync(() async {
          await localDb.upsertCachedProfile({
            'user_id': 'user-a',
            'display_name': 'Alice Demo',
            'email': 'alice@example.invalid',
            'ic_number': '000000005001',
            'ic_number_masked': '900101-**-5001',
            'profile_state': 'active',
            'enrolment_status': 'ENROLMENT_COMPLETED',
            'updated_at': '2027-01-01T08:00:00Z',
          });
          await localDb.replaceReceiptsForUser('user-a', [
            ReceiptRecord(
              id: 'tx-a-1',
              userId: 'user-a',
              reference: 'SFG-A-001',
              type: 'purchase',
              merchantName: 'Waterfront Demo',
              merchantLocation: 'Kuching',
              amountMyr: 12.50,
              balanceAfter: 87.50,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 10),
              isCachedOffline: true,
            ).toDbRow(),
          ]);
        });

        final mockClient = _MockSupabaseClient();
        final mockAuth = _MockGoTrueClient();
        final session = _makeSession('user-a');
        when(() => mockClient.auth).thenReturn(mockAuth);
        when(() => mockAuth.currentSession).thenReturn(session);
        when(() => mockAuth.currentUser).thenReturn(session.user);
        when(() => mockAuth.signOut()).thenAnswer((_) async {});
        when(() => mockClient.from('profiles'))
            .thenThrow(const SocketException('No internet'));

        final authRepo = SupabaseAuthRepository(
          client: mockClient,
          localDb: localDb,
        );
        final receiptRepo = CachingReceiptRepository(
          remoteDataSource: _OfflineRemoteReceipts(),
          localDb: localDb,
          currentUserIdProvider: () => session.user.id,
        );

        final deps = AppDependencies(
          config: testConfig,
          authRepository: authRepo,
          faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
          dashboardRepository: FakeDashboardRepository(),
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(),
          profileRepository: FakeProfileRepository(),
          mediaPickerService: FakeMediaPickerService(),
          receiptRepository: receiptRepo,
          notificationRepository: SqliteNotificationRepository(
            localDb: localDb,
            currentUserIdProvider: () => session.user.id,
          ),
          localNotificationService: FakeLocalNotificationService(),
          serverAddressStore: InMemoryServerAddressStore(),
          localDb: localDb,
        );

        await tester.pumpWidget(
          SfgApp(dependencies: deps, mapTileProvider: FakeTileProvider()),
        );
        await _pumpWithRealIo(tester);

        verifyNever(() => mockAuth.signOut());
        expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);

        await tester.tap(find.text('Receipts').last);
        await _pumpWithRealIo(tester);

        expect(
          find.byKey(const Key('receipts_offline_banner')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('receipt_item_tx-a-1')));
        await _pumpWithRealIo(tester);

        expect(find.text('SFG-A-001'), findsOneWidget);
      },
    );

    test('Gap 1b: invalid session signs out, while offline error preserves session', () async {
      final localDb = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(localDb.close);

      await localDb.upsertCachedProfile({
        'user_id': 'user-a',
        'display_name': 'Alice Demo',
        'email': 'alice@example.invalid',
        'ic_number': '000000005001',
        'ic_number_masked': '900101-**-5001',
        'profile_state': 'active',
        'enrolment_status': 'ENROLMENT_COMPLETED',
        'updated_at': '2027-01-01T08:00:00Z',
      });

      final mockClient = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      final session = _makeSession('user-a');
      when(() => mockClient.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentSession).thenReturn(session);
      when(() => mockAuth.currentUser).thenReturn(session.user);
      when(() => mockAuth.signOut()).thenAnswer((_) async {});
      when(() => mockClient.from('profiles'))
          .thenThrow(const AuthException('JWT expired'));

      final authRepo = SupabaseAuthRepository(
        client: mockClient,
        localDb: localDb,
      );
      addTearDown(authRepo.dispose);

      final result = await authRepo.restoreSession();
      expect(result, isNull);
      verify(() => mockAuth.signOut()).called(1);
      expect(await localDb.getCachedProfile('user-a'), isNull);
    });

    test(
      'Cross-user isolation: cached profile, receipts, and alerts never leak',
      () async {
        final localDb = SfgLocalDb(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        addTearDown(localDb.close);

        await localDb.upsertCachedProfile({
          'user_id': 'user-a',
          'display_name': 'Alice Demo',
          'email': 'alice@example.invalid',
          'ic_number': '000000005001',
          'ic_number_masked': '900101-**-5001',
          'profile_state': 'active',
          'enrolment_status': 'ENROLMENT_COMPLETED',
          'updated_at': '2027-01-01T08:00:00Z',
        });
        await localDb.replaceReceiptsForUser('user-a', [
          ReceiptRecord(
            id: 'tx-a-1',
            userId: 'user-a',
            reference: 'SFG-A-001',
            type: 'purchase',
            merchantName: 'Waterfront Demo',
            amountMyr: 12.50,
            balanceAfter: 87.50,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 10),
            isCachedOffline: true,
          ).toDbRow(),
        ]);

        String? activeUser = 'user-a';
        final notifRepo = SqliteNotificationRepository(
          localDb: localDb,
          currentUserIdProvider: () => activeUser,
        );
        await notifRepo.recordAlert(
          userId: 'user-a',
          id: 'alert-a-1',
          title: 'Payment completed',
          body: 'Payment of MYR 12.50 at Waterfront Demo',
          createdAt: DateTime(2027, 1, 1, 10),
        );

        // Switch to User B.
        activeUser = 'user-b';
        expect(await localDb.getCachedProfile('user-b'), isNull);
        expect(await localDb.getReceiptsForUser('user-b'), isEmpty);
        expect(await notifRepo.listNotifications(), isEmpty);

        // Explicit sign-out removes User A's cached profile.
        final mockClient = _MockSupabaseClient();
        final mockAuth = _MockGoTrueClient();
        when(() => mockClient.auth).thenReturn(mockAuth);
        when(() => mockAuth.currentUser)
            .thenReturn(_makeSession('user-a').user);
        when(() => mockAuth.signOut()).thenAnswer((_) async {});
        final authRepo = SupabaseAuthRepository(
          client: mockClient,
          localDb: localDb,
        );
        addTearDown(authRepo.dispose);

        await authRepo.signOut();
        expect(await localDb.getCachedProfile('user-a'), isNull);
      },
    );

    testWidgets(
      'Gap 2: asks for notification permission once on dashboard and keeps working when declined',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final permService = FakeNotificationPermissionService(
          initialStatus: NotificationPermissionStatus.denied,
        );

        final deps = AppDependencies(
          config: testConfig,
          authRepository: FakeAuthRepository(initialUser: activeUserA),
          faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
          dashboardRepository: FakeDashboardRepository(),
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(),
          profileRepository: FakeProfileRepository(),
          mediaPickerService: FakeMediaPickerService(),
          receiptRepository: CachingReceiptRepository(
            remoteDataSource: _OfflineRemoteReceipts(),
            localDb: SfgLocalDb(
              databaseFactory: databaseFactoryFfi,
              databasePath: inMemoryDatabasePath,
            ),
            currentUserIdProvider: () => activeUserA.id,
          ),
          notificationRepository: FakeNotificationRepository(),
          localNotificationService: FakeLocalNotificationService(),
          notificationPermissionService: permService,
          serverAddressStore: InMemoryServerAddressStore(),
        );

        await tester.pumpWidget(SfgApp(dependencies: deps));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('notif_perm_allow_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('notif_perm_decline_button')),
          findsOneWidget,
        );
        expect(find.textContaining('kiosk payment'), findsOneWidget);

        await tester.tap(find.byKey(const Key('notif_perm_decline_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('notif_perm_allow_button')), findsNothing);
        expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);
        expect(await permService.hasPrompted(), isTrue);
        expect(permService.requestCount, 0);

        // Re-mounting Dashboard with the same prompted service does not ask again.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(SfgApp(dependencies: deps));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('notif_perm_allow_button')), findsNothing);
      },
    );

    testWidgets('Gap 2b: tapping Allow requests OS permission once', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final permService = FakeNotificationPermissionService(
        initialStatus: NotificationPermissionStatus.denied,
      );

      final deps = AppDependencies(
        config: testConfig,
        authRepository: FakeAuthRepository(initialUser: activeUserA),
        faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
        dashboardRepository: FakeDashboardRepository(),
        kioskRepository: FakeKioskRepository(),
        locationService: FakeLocationService(),
        profileRepository: FakeProfileRepository(),
        mediaPickerService: FakeMediaPickerService(),
        receiptRepository: CachingReceiptRepository(
          remoteDataSource: _OfflineRemoteReceipts(),
          localDb: SfgLocalDb(
            databaseFactory: databaseFactoryFfi,
            databasePath: inMemoryDatabasePath,
          ),
          currentUserIdProvider: () => activeUserA.id,
        ),
        notificationRepository: FakeNotificationRepository(),
        localNotificationService: FakeLocalNotificationService(),
        notificationPermissionService: permService,
        serverAddressStore: InMemoryServerAddressStore(),
      );

      await tester.pumpWidget(SfgApp(dependencies: deps));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('notif_perm_allow_button')));
      await tester.pumpAndSettle();

      expect(permService.requestCount, 1);
      expect(await permService.hasPrompted(), isTrue);
    });

    testWidgets(
      'Gap 3: AppDependencies.live uses SqliteNotificationRepository, starts empty, and saves per-user alerts',
      (tester) async {
        final localDb = SfgLocalDb(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        addTearDown(() async => tester.runAsync(localDb.close));

        String? currentUserId = 'user-a';
        final mockClient = _MockSupabaseClient();
        final mockAuth = _MockGoTrueClient();
        when(() => mockClient.auth).thenReturn(mockAuth);
        when(() => mockAuth.currentUser).thenAnswer(
          (_) =>
              currentUserId == null ? null : _makeSession(currentUserId).user,
        );
        when(() => mockAuth.currentSession).thenReturn(null);

        final deps = AppDependencies.live(
          testConfig,
          supabaseClient: mockClient,
          serverAddressStore: InMemoryServerAddressStore(),
          localDb: localDb,
        );

        expect(
          deps.notificationRepository,
          isA<SqliteNotificationRepository>(),
        );
        expect(
          deps.notificationRepository,
          isNot(isA<FakeNotificationRepository>()),
        );

        final initialItems = await tester.runAsync(
          () => deps.notificationRepository.listNotifications(),
        );
        expect(initialItems, isEmpty);

        // Show empty state in UI.
        final cubit = NotificationsCubit(
          notificationRepository: deps.notificationRepository,
        );
        addTearDown(cubit.close);
        await tester.runAsync(() => cubit.loadNotifications(userId: 'user-a'));

        await tester.pumpWidget(
          BlocProvider<NotificationsCubit>.value(
            value: cubit,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const NotificationsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No notifications yet.'), findsOneWidget);

        // Record real payment and top-up alerts even when OS pop-up throws.
        final receiptRepo = _MutableReceiptRepo()
          ..items = [
            ReceiptRecord(
              id: 'old-1',
              userId: 'user-a',
              reference: 'REF-0',
              type: 'purchase',
              merchantName: 'Old Kiosk',
              amountMyr: 5.00,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 8, 0),
              isCachedOffline: true,
            ),
          ];
        final poller = TransactionNotificationPoller(
          receiptRepository: receiptRepo,
          notificationService: _ThrowingLocalNotificationService(),
          notificationRepository: deps.notificationRepository,
        );
        addTearDown(poller.stop);

        await tester.runAsync(() => poller.start(userId: 'user-a'));
        receiptRepo.items = [
          ...receiptRepo.items,
          ReceiptRecord(
            id: 'tx-pay-1',
            userId: 'user-a',
            reference: 'REF-1',
            type: 'purchase',
            merchantName: 'Waterfront Kiosk',
            amountMyr: 14.20,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 9, 0),
            isCachedOffline: true,
          ),
          ReceiptRecord(
            id: 'tx-topup-1',
            userId: 'user-a',
            reference: 'REF-2',
            type: 'topup',
            merchantName: 'Wallet Top-Up',
            amountMyr: 30.00,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 9, 5),
            isCachedOffline: true,
          ),
        ];
        await tester.runAsync(() => poller.pollNow(userId: 'user-a'));

        final userAAlerts = await tester.runAsync(
          () => deps.notificationRepository.listNotifications(userId: 'user-a'),
        );
        expect(userAAlerts!.length, 2);
        expect(
          userAAlerts.map((a) => a.body),
          containsAll([
            'Payment of MYR 14.20 at Waterfront Kiosk',
            'Wallet topped up',
          ]),
        );

        // User B must see zero of User A's alerts.
        currentUserId = 'user-b';
        final userBAlerts = await tester.runAsync(
          () => deps.notificationRepository.listNotifications(),
        );
        expect(userBAlerts, isEmpty);
      },
    );

    testWidgets(
      'Gap 4: app resume re-checks profile state and moves suspended user to suspended screen',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final authRepo = FakeAuthRepository(initialUser: activeUserA);

        final deps = AppDependencies(
          config: testConfig,
          authRepository: authRepo,
          faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
          dashboardRepository: FakeDashboardRepository(),
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(),
          profileRepository: FakeProfileRepository(),
          mediaPickerService: FakeMediaPickerService(),
          receiptRepository: _MutableReceiptRepo(),
          notificationRepository: FakeNotificationRepository(),
          localNotificationService: FakeLocalNotificationService(),
          serverAddressStore: InMemoryServerAddressStore(),
        );

        await tester.pumpWidget(SfgApp(dependencies: deps));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);

        authRepo.setAccountStateForTesting(
          activeUserA.id,
          AccountState.suspended,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('suspended_message_text')), findsOneWidget);
      },
    );

    testWidgets(
      'Gap 4b: periodic check moves suspended user to suspended screen and stops polling',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final authRepo = _CountingFakeAuthRepository(initialUser: activeUserA);
        final receiptRepo = _MutableReceiptRepo();

        final deps = AppDependencies(
          config: testConfig,
          authRepository: authRepo,
          faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
          dashboardRepository: FakeDashboardRepository(),
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(),
          profileRepository: FakeProfileRepository(),
          mediaPickerService: FakeMediaPickerService(),
          receiptRepository: receiptRepo,
          notificationRepository: FakeNotificationRepository(),
          localNotificationService: FakeLocalNotificationService(),
          serverAddressStore: InMemoryServerAddressStore(),
        );

        await tester.pumpWidget(
          SfgApp(
            dependencies: deps,
            enableNotificationPoller: true,
            pollInterval: const Duration(milliseconds: 500),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);

        authRepo.setAccountStateForTesting(
          activeUserA.id,
          AccountState.suspended,
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('suspended_message_text')), findsOneWidget);
        final callsAtSuspension = authRepo.refreshCalls;
        final loadsAtSuspension = receiptRepo.loadCount;

        // Further timer ticks do not poll after suspension.
        await tester.pump(const Duration(seconds: 2));
        expect(authRepo.refreshCalls, callsAtSuspension);
        expect(receiptRepo.loadCount, loadsAtSuspension);
      },
    );
  });
}
