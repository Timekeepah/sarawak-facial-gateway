import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Set DELAY_A=false to run the ordinary switch as a control.
const delayFirst = bool.fromEnvironment('DELAY_A', defaultValue: true);
final firstReceiptResponse = Completer<void>();
final firstDashboardResponse = Completer<void>();

class _UserScopedDashboardRepo implements DashboardRepository {
  _UserScopedDashboardRepo(this._currentUserId);

  final String? Function() _currentUserId;
  final StreamController<DashboardSnapshot> _controller =
      StreamController<DashboardSnapshot>.broadcast();

  DashboardSnapshot _snapshotFor(String? userId) {
    if (userId == 'user-b') {
      return DashboardSnapshot(
        greetingName: 'Bob',
        wallet: const WalletSummary(
          currency: 'MYR',
          availableBalance: 15.00,
          familyMemberCount: 0,
        ),
        recentActivity: [
          DashboardActivityItem(
            id: 'bob-act-1',
            title: 'Bob Top-Up',
            amount: 15.00,
            isCredit: true,
            occurredAt: DateTime(2027, 1, 1, 11),
          ),
        ],
      );
    }
    return DashboardSnapshot(
      greetingName: 'Alice',
      wallet: const WalletSummary(
        currency: 'MYR',
        availableBalance: 250.00,
        familyMemberCount: 0,
      ),
      recentActivity: [
        DashboardActivityItem(
          id: 'alice-act-1',
          title: 'Alice Cafe',
          amount: 25.00,
          isCredit: false,
          occurredAt: DateTime(2027, 1, 1, 10),
        ),
      ],
    );
  }

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async {
    final snap = _snapshotFor(_currentUserId());
    if (delayFirst && snap.greetingName == 'Alice') {
      await firstDashboardResponse.future;
    }
    _controller.add(snap);
    return snap;
  }

  @override
  Future<void> simulateTopUp(double amount) async {}

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}

class _UserScopedReceiptRepo implements ReceiptRepository {
  _UserScopedReceiptRepo(this._rowsByUser);
  final Map<String, List<ReceiptRecord>> _rowsByUser;

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async {
    for (final row in _rowsByUser[userId] ?? const <ReceiptRecord>[]) {
      if (row.id == id) return row;
    }
    return null;
  }

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async =>
      _rowsByUser[userId] ?? const [];

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async {
    if (delayFirst && userId == 'user-a') {
      await firstReceiptResponse.future;
    }
    return ReceiptLoadResult(
      receipts: _rowsByUser[userId] ?? const [],
      isOffline: false,
    );
  }

  @override
  Future<void> syncReceipts({String? userId}) async {}
}

class _NamedFakeProfileRepo extends FakeProfileRepository {
  final Map<String, String> namesByUser = {
    'user-a': 'Alice Demo',
    'user-b': 'Bob Demo',
  };

  @override
  Future<CitizenProfile> getProfile({String? userId}) async {
    final id = userId ?? 'user-a';
    return CitizenProfile(
      userId: id,
      displayName: namesByUser[id] ?? 'Citizen',
      icNumberMasked: id == 'user-b' ? '••••••-••-0002' : '••••••-••-0001',
      enrolmentStatus: 'ENROLMENT_COMPLETED',
    );
  }
}

void main() {
  sqfliteFfiInit();

  const testConfig = AppConfig(
    supabaseUrl: 'https://example.invalid',
    supabasePublishableKey: 'fixture',
    faceApiBaseUrl: 'https://face.example.invalid',
    environment: 'test',
  );

  group('Finding 1', () {
    testWidgets('late replies must not change the second account on screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const userA = AuthUser(
        id: 'user-a',
        displayName: 'Alice Demo',
        icNumber: '000000000001',
        icNumberMasked: '••••••-••-0001',
        email: 'alice@example.invalid',
        accountState: AccountState.active,
      );
      const userB = AuthUser(
        id: 'user-b',
        displayName: 'Bob Demo',
        icNumber: '000000000002',
        icNumberMasked: '••••••-••-0002',
        email: 'bob@example.invalid',
        accountState: AccountState.active,
      );

      final localDb = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(() async => tester.runAsync(localDb.close));

      // Seed User A local cache rows simulating a real device session.
      await tester.runAsync(() async {
        await localDb.upsertCachedProfile({
          'user_id': 'user-a',
          'display_name': 'Alice Demo',
          'email': 'alice@example.invalid',
          'ic_number': '000000000001',
          'ic_number_masked': '••••••-••-0001',
          'profile_state': 'active',
          'enrolment_status': 'ENROLMENT_COMPLETED',
          'updated_at': '2027-01-01T08:00:00Z',
        });
        await localDb.replaceReceiptsForUser('user-a', [
          ReceiptRecord(
            id: 'tx-a-1',
            userId: 'user-a',
            reference: 'SFG-A-001',
            merchantName: 'Alice Cafe',
            amountMyr: 25.00,
            balanceAfter: 250.00,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 10),
            isCachedOffline: true,
          ).toDbRow(),
        ]);
        await localDb.upsertAlertForUser('user-a', {
          'id': 'alert-a-1',
          'title': 'Payment completed',
          'body': 'Alice private alert',
          'created_at': '2027-01-01T10:00:00Z',
          'is_read': 0,
        });
      });

      String? activeUserId = 'user-a';
      final authRepo = FakeAuthRepository(
        initialUser: userA,
        seededAccounts: {
          '000000000001': (password: 'Pass1234', user: userA),
          '000000000002': (password: 'Pass5678', user: userB),
        },
      );

      final deps = AppDependencies(
        config: testConfig,
        authRepository: authRepo,
        faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
        dashboardRepository: _UserScopedDashboardRepo(() => activeUserId),
        kioskRepository: FakeKioskRepository(),
        locationService: FakeLocationService(),
        profileRepository: _NamedFakeProfileRepo(),
        mediaPickerService: FakeMediaPickerService(),
        receiptRepository: _UserScopedReceiptRepo({
          'user-a': [
            ReceiptRecord(
              id: 'tx-a-1',
              userId: 'user-a',
              reference: 'SFG-A-001',
              merchantName: 'Alice Cafe',
              amountMyr: 25.00,
              balanceAfter: 250.00,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 10),
              isCachedOffline: true,
            ),
          ],
          'user-b': [
            ReceiptRecord(
              id: 'tx-b-2',
              userId: 'user-b',
              reference: 'SFG-B-002',
              merchantName: 'Bob Mart',
              amountMyr: 15.00,
              balanceAfter: 15.00,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 11),
              isCachedOffline: true,
            ),
          ],
        }),
        notificationRepository: SqliteNotificationRepository(
          localDb: localDb,
          currentUserIdProvider: () => activeUserId,
        ),
        localNotificationService: FakeLocalNotificationService(),
        serverAddressStore: InMemoryServerAddressStore(),
        localDb: localDb,
      );

      await tester.pumpWidget(SfgApp(dependencies: deps));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }

      // User A sees Alice's dashboard data.
      if (!delayFirst) {
        expect(find.text('MYR 250.00'), findsOneWidget);
        expect(find.text('Hello, Alice.'), findsOneWidget);
      }

      // Sign out via Profile screen.
      await tester.tap(find.text('Profile').last);
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      final logoutBtn = find.byKey(const Key('profile_signout_button'));
      await tester.ensureVisible(logoutBtn);
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      // Log in as User B (sign-out redirects to /login).
      activeUserId = 'user-b';
      await tester.enterText(
        find.byKey(const Key('login_ic_field')),
        '000000000002',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass5678',
      );
      final loginBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }

      // User B must see ONLY Bob's balance and greeting, never Alice's!
      expect(find.text('MYR 15.00'), findsOneWidget);
      expect(find.text('Hello, Bob.'), findsOneWidget);
      expect(find.text('MYR 250.00'), findsNothing);
      expect(find.text('Hello, Alice.'), findsNothing);

      await tester.tap(find.text('Receipts').last);
      await tester.pumpAndSettle();
      expect(find.text('Bob Mart'), findsOneWidget);
      expect(find.text('Alice Cafe'), findsNothing);
      firstReceiptResponse.complete();
      firstDashboardResponse.complete();
      await tester.pumpAndSettle();
      final after = <String>[
        for (final label in ['Bob Mart', 'Alice Cafe'])
          if (find.text(label).evaluate().isNotEmpty) label,
      ];
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      for (final label in [
        'Hello, Bob.',
        'Hello, Alice.',
        'MYR 250.00',
        'MYR 15.00',
      ]) {
        if (find.text(label).evaluate().isNotEmpty) after.add(label);
      }
      expect(after, ['Bob Mart', 'Hello, Bob.', 'MYR 15.00']);
    });
  });
}
