import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/secure_supabase_local_storage.dart';
import 'package:sfg_mobile/features/auth/presentation/review_activate_screen.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/profile/presentation/data_storage_screen.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

class _SingleReceiptRepo implements ReceiptRepository {
  _SingleReceiptRepo(this.record);

  final ReceiptRecord record;

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async =>
      record;

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => [record];

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(receipts: [record], isOffline: false);

  @override
  Future<void> syncReceipts({String? userId}) async {}
}

class _FailingTopUpDashboardRepo implements DashboardRepository {
  final _controller = StreamController<DashboardSnapshot>.broadcast();

  @override
  Stream<DashboardSnapshot> watchDashboard() => _controller.stream;

  @override
  Future<DashboardSnapshot> refresh() async => const DashboardSnapshot(
    greetingName: 'Alep',
    wallet: WalletSummary(
      currency: 'MYR',
      availableBalance: 50,
      familyMemberCount: 0,
    ),
    recentActivity: [],
  );

  @override
  Future<void> simulateTopUp(double amount) async {
    throw StateError('Simulated lost connection');
  }

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}

void main() {
  test(
    'Fault 3: BiometricApiClient refuses 3xx redirects without following them',
    () async {
      final seenHosts = <String>[];
      final client = MockClient.streaming((request, bodyStream) async {
        seenHosts.add(request.url.host);
        expect(request.followRedirects, isFalse);
        return http.StreamedResponse(
          const Stream<List<int>>.empty(),
          302,
          headers: {'location': 'https://evil.invalid/steal'},
        );
      });

      final api = BiometricApiClient(
        baseUrlResolver: () async => 'https://approved.invalid',
        accessTokenResolver: () async => 'tok-123',
        httpClient: client,
      );
      addTearDown(api.close);

      await expectLater(
        () => api.startSession(BiometricPurpose.enrol),
        throwsA(isA<FaceScanException>()),
      );
      await expectLater(
        () => api.capture(
          session: const BiometricSession(
            sessionId: 's1',
            nonce: 'n1',
            purpose: BiometricPurpose.enrol,
            requiredPositions: ['front', 'right', 'left'],
            positionsComplete: [],
          ),
          pose: FacePose.front,
          jpegBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
        ),
        throwsA(isA<FaceScanException>()),
      );
      expect(seenHosts, ['approved.invalid', 'approved.invalid']);
    },
  );

  test(
    'Fault 3: FaceApiEndpointResolver ignores overrides when disabled',
    () async {
      final store = InMemoryServerAddressStore(
        initialOverride: 'https://approved.invalid',
      );
      final resolver = FaceApiEndpointResolver(
        store: store,
        defaultBaseUrl: 'https://default.invalid',
        allowedOverrideHosts: const {'approved.invalid'},
        allowOverride: false,
      );
      expect(await resolver.resolve(), 'https://default.invalid');
    },
  );

  testWidgets(
    'Fault 7: DashboardScreen displays error banner after failed top-up',
    (tester) async {
      final repo = _FailingTopUpDashboardRepo();
      final bloc = DashboardBloc(dashboardRepository: repo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(() async {
        await bloc.close();
        repo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<DashboardBloc>.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      bloc.add(const DashboardTopUpSimulated(amount: 20));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_error_banner')), findsOneWidget);
      expect(find.text('Unable to process demo top-up.'), findsOneWidget);
    },
  );

  testWidgets(
    'Fault 11: ReceiptDetailScreen shows Not recorded when authMethod is missing and Guardian PIN otherwise',
    (tester) async {
      final missingMethod = ReceiptRecord(
        id: 'r1',
        userId: 'u1',
        reference: 'REF-1',
        type: 'purchase',
        merchantName: 'Kiosk 1',
        amountMyr: 10,
        balanceAfter: 40,
        status: 'COMPLETED',
        issuedAt: DateTime(2027, 1, 1),
        isCachedOffline: true,
      );
      await tester.pumpWidget(
        RepositoryProvider<ReceiptRepository>.value(
          value: _SingleReceiptRepo(missingMethod),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ReceiptDetailScreen(receiptId: 'r1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Not recorded'), findsOneWidget);

      final guardianMethod = ReceiptRecord(
        id: 'r2',
        userId: 'u1',
        reference: 'REF-2',
        type: 'purchase',
        merchantName: 'Kiosk 2',
        amountMyr: 12,
        balanceAfter: 28,
        status: 'COMPLETED',
        authMethod: 'guardian_pin',
        issuedAt: DateTime(2027, 1, 2),
        isCachedOffline: true,
      );
      await tester.pumpWidget(
        RepositoryProvider<ReceiptRepository>.value(
          value: _SingleReceiptRepo(guardianMethod),
          child: MaterialApp(
            key: const ValueKey('guardian-app'),
            theme: AppTheme.light,
            home: const ReceiptDetailScreen(receiptId: 'r2'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Guardian PIN'), findsOneWidget);
    },
  );

  testWidgets(
    'Fault 12: DataStorageScreen lists session, minimal profile, alerts, and debug-only override',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const DataStorageScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Login session'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Minimal offline profile'),
        200,
      );
      expect(find.text('Minimal offline profile'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Saved payment and top-up alerts'),
        200,
      );
      expect(find.text('Saved payment and top-up alerts'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Debug-only server address override'),
        200,
      );
      expect(find.text('Debug-only server address override'), findsOneWidget);
    },
  );

  test('Wireframe small 1: consentText matches CONTRACT.md section 6.4', () {
    expect(
      FaceScanMessages.consentText,
      'This university prototype sends camera frames to the SFG face service '
      'to identify you at participating kiosks. We use an encrypted numeric '
      'face template. It can be stored on the service computer and in the '
      'database, including incomplete attempts on the computer. Re-enrolment '
      'replaces the active template. Earlier versions may remain stored. We '
      'do not keep a permanent camera picture.',
    );
  });

  testWidgets(
    'Wireframe small 2: ReviewActivateScreen provides Sign out action',
    (tester) async {
      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          displayName: 'Test Citizen',
          email: 't@example.invalid',
          icNumber: '000000001234',
          icNumberMasked: '****-**-1234',
          accountState: AccountState.pendingReview,
          enrolmentStatus: 'enrolled',
        ),
      );
      final authBloc = AuthBloc(authRepository: authRepo)
        ..add(const AuthSessionRequested());
      addTearDown(() async {
        await authBloc.close();
        authRepo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ReviewActivateScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final signOutButton = find.byKey(const Key('review_signout_button'));
      expect(signOutButton, findsOneWidget);
      await tester.ensureVisible(signOutButton);
      await tester.tap(signOutButton);
      await tester.pumpAndSettle();

      expect(authBloc.state.isAuthenticated, isFalse);
    },
  );

  testWidgets('Item 7: ReceiptDetailScreen renders Face for face_only method', (
    tester,
  ) async {
    final faceOnly = ReceiptRecord(
      id: 'r-face',
      userId: 'u1',
      reference: 'REF-FACE',
      type: 'purchase',
      merchantName: 'Kiosk Face',
      amountMyr: 8,
      balanceAfter: 20,
      status: 'COMPLETED',
      authMethod: 'face_only',
      issuedAt: DateTime(2027, 1, 2),
      isCachedOffline: false,
    );
    await tester.pumpWidget(
      RepositoryProvider<ReceiptRepository>.value(
        value: _SingleReceiptRepo(faceOnly),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ReceiptDetailScreen(receiptId: 'r-face'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Face'), findsOneWidget);
  });

  test('Item 8: SecureSupabaseLocalStorage derives sb-<host>-auth-token and clears legacy store', () async {
    expect(
      SecureSupabaseLocalStorage.legacyPersistSessionKeyForUrl(
        'https://demo123.supabase.co',
      ),
      'sb-demo123-auth-token',
    );
    expect(
      SecureSupabaseLocalStorage.legacyPersistSessionKeyForUrl(''),
      isNull,
    );
    final legacy = _FakeLegacyStorage();
    final secure = SecureSupabaseLocalStorage(
      supabaseUrl: 'https://demo123.supabase.co',
      legacyStorage: legacy,
    );
    await secure.initialize();
    expect(legacy.initialized, isTrue);
    expect(legacy.removed, isTrue);
  });

  testWidgets(
    'Item 9b: DataStorageScreen mentions temporary camera image deleted after reading',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const DataStorageScreen()),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Face scan photos'), 200);
      expect(find.textContaining('temporary image file'), findsOneWidget);
      expect(
        find.textContaining('deletes immediately after reading'),
        findsOneWidget,
      );
    },
  );
}

class _FakeLegacyStorage extends LocalStorage {
  bool initialized = false;
  bool removed = false;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> hasAccessToken() async => false;

  @override
  Future<String?> accessToken() async => null;

  @override
  Future<void> persistSession(String persistSessionString) async {}

  @override
  Future<void> removePersistedSession() async {
    removed = true;
  }
}
