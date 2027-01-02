import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/presentation/set_pin_screen.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/help/presentation/help_video_screen.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosk_detail_screen.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/profile/presentation/change_pin_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/data_storage_screen.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipts_screen.dart';

class _MockDashboardRepo extends Mock implements DashboardRepository {}

class _MockReceiptRepo extends Mock implements ReceiptRepository {}

class _EmptyTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  testWidgets(
    'Item 1: ReceiptDetailScreen and DashboardScreen format dates in readable local time',
    (tester) async {
      final utcTime = DateTime.utc(2027, 1, 1, 23, 30);
      final local = utcTime.toLocal();
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      final expectedDate =
          '${local.day} ${months[local.month - 1]} ${local.year}';
      final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      final period = local.hour < 12 ? 'AM' : 'PM';
      final expectedDateTime = '$expectedDate, $hour12:$minute $period';

      final receiptRepo = _MockReceiptRepo();
      final record = ReceiptRecord(
        id: 'rcp-date',
        userId: 'u1',
        reference: 'REF-1',
        type: 'topup',
        merchantName: 'Wallet Top-Up',
        amountMyr: 100,
        balanceAfter: 100,
        status: 'completed',
        authMethod: 'app_topup',
        issuedAt: utcTime,
        isCachedOffline: false,
      );
      when(
        () => receiptRepo.getReceiptById(
          'rcp-date',
          userId: any(named: 'userId'),
        ),
      ).thenAnswer((_) async => record);
      when(() => receiptRepo.loadReceipts(userId: any(named: 'userId')))
          .thenAnswer(
            (_) async =>
                ReceiptLoadResult(receipts: [record], isOffline: false),
          );

      final receiptsCubit = ReceiptsCubit(receiptRepository: receiptRepo);
      addTearDown(receiptsCubit.close);
      await receiptsCubit.loadReceipts(userId: 'u1');

      await tester.pumpWidget(
        RepositoryProvider<ReceiptRepository>.value(
          value: receiptRepo,
          child: BlocProvider<ReceiptsCubit>.value(
            value: receiptsCubit,
            child: MaterialApp(
              theme: AppTheme.light,
              home: ReceiptDetailScreen(
                receiptId: 'rcp-date',
                tileProvider: _EmptyTileProvider(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(expectedDateTime), findsOneWidget);
      expect(find.text(utcTime.toIso8601String()), findsNothing);

      final dashRepo = _MockDashboardRepo();
      final snapshot = DashboardSnapshot(
        greetingName: 'Demo',
        wallet: const WalletSummary(
          currency: 'MYR',
          availableBalance: 100,
          familyMemberCount: 0,
        ),
        recentActivity: [
          DashboardActivityItem(
            id: 'a1',
            title: 'Wallet Top-Up',
            amount: 100,
            isCredit: true,
            occurredAt: utcTime,
          ),
        ],
      );
      when(() => dashRepo.refresh()).thenAnswer((_) async => snapshot);
      when(() => dashRepo.watchDashboard())
          .thenAnswer((_) => const Stream.empty());
      final dashBloc = DashboardBloc(dashboardRepository: dashRepo)
        ..add(const DashboardSubscriptionRequested());
      addTearDown(dashBloc.close);

      await tester.pumpWidget(
        BlocProvider<DashboardBloc>.value(
          value: dashBloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: DashboardScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(expectedDate), findsOneWidget);
      expect(
        find.text(
          '${utcTime.year}-${utcTime.month.toString().padLeft(2, '0')}-${utcTime.day.toString().padLeft(2, '0')}',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Item 2: SetPinScreen rejects weak PIN immediately and Back clears both entries and error',
    (tester) async {
      tester.view.physicalSize = const Size(411, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(
          id: 'u1',
          displayName: 'Demo',
          icNumber: '900101135555',
          icNumberMasked: '••••••-••-5555',
          email: 'demo@example.invalid',
          accountState: AccountState.pendingPin,
        ),
      );
      final authBloc = AuthBloc(authRepository: authRepo)
        ..add(const AuthSessionRequested());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SetPinScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> enterDigits(String digits) async {
        for (final ch in digits.split('')) {
          await tester.tap(find.byKey(Key('pin_key_$ch')));
          await tester.pump();
        }
      }

      // Enter weak PIN 111111 -> rejected immediately on step 1.
      await enterDigits('111111');
      final continueBtn = find.byKey(const Key('set_pin_submit_button'));
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Choose a less predictable six-digit PIN.'),
        findsOneWidget,
      );
      expect(find.text('Create a 6-digit PIN'), findsOneWidget);

      // Enter valid PIN 258046 -> advance to confirm step.
      await enterDigits('258046');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(find.text('Confirm your 6-digit PIN'), findsOneWidget);

      // Enter mismatch -> error appears.
      await enterDigits('258049');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('set_pin_error_text')), findsOneWidget);

      // Tap Back -> returns to step 1, clears BOTH entries (Continue disabled) and error.
      final backBtn = find.text('Back');
      await tester.ensureVisible(backBtn);
      await tester.tap(backBtn);
      await tester.pumpAndSettle();

      expect(find.text('Create a 6-digit PIN'), findsOneWidget);
      expect(find.byKey(const Key('set_pin_error_text')), findsNothing);
      final submitWidget = tester.widget<FilledButton>(continueBtn);
      expect(submitWidget.onPressed, isNull);
    },
  );

  testWidgets(
    'Item 3: ReceiptsScreen allows long merchant names up to 2 lines',
    (tester) async {
      final receiptRepo = _MockReceiptRepo();
      final record = ReceiptRecord(
        id: 'rcp-long',
        userId: 'u1',
        reference: 'SFG-DEMO-1002',
        type: 'purchase',
        merchantName: 'Demo Samarahan Hub Kiosk',
        merchantLocation: 'Kota Samarahan',
        amountMyr: 40,
        balanceAfter: 260,
        status: 'completed',
        issuedAt: DateTime(2026, 12, 31, 17, 40),
        isCachedOffline: true,
      );
      when(() => receiptRepo.loadReceipts(userId: any(named: 'userId')))
          .thenAnswer(
            (_) async =>
                ReceiptLoadResult(receipts: [record], isOffline: false),
          );

      final cubit = ReceiptsCubit(receiptRepository: receiptRepo);
      addTearDown(cubit.close);
      await cubit.loadReceipts(userId: 'u1');

      await tester.pumpWidget(
        BlocProvider<ReceiptsCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ReceiptsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final nameText = tester.widget<Text>(
        find.text('Demo Samarahan Hub Kiosk'),
      );
      expect(nameText.maxLines, 2);
    },
  );

  testWidgets(
    'Item 4: Change PIN, Data and storage, Help video, and Kiosk map use SfgDoorwayScaffold',
    (tester) async {
      final profileRepo = FakeProfileRepository();
      await tester.pumpWidget(
        RepositoryProvider<ProfileRepository>.value(
          value: profileRepo,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ChangePinScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SfgDoorwayScaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const DataStorageScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SfgDoorwayScaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HelpVideoScreen(
            controllerFactory: () => _StubVideoController(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SfgDoorwayScaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);

      final kioskRepo = FakeKioskRepository();
      final kioskCubit = KioskCubit(kioskRepository: kioskRepo);
      addTearDown(kioskCubit.close);
      await kioskCubit.loadKiosks(latitude: 1.55, longitude: 110.34);
      final firstKioskId = kioskCubit.state.kiosks.first.id;
      await tester.pumpWidget(
        RepositoryProvider.value(
          value: kioskRepo,
          child: BlocProvider.value(
            value: kioskCubit,
            child: MaterialApp(
              theme: AppTheme.light,
              home: KioskDetailScreen(
                kioskId: firstKioskId,
                tileProvider: _EmptyTileProvider(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SfgDoorwayScaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
    },
  );

  test('Item 5: preview sample data tells one consistent story', () async {
    final dash = await FakeDashboardRepository().refresh();
    final receipts = await FakeReceiptRepository().listReceipts();
    final netTotal = receipts.fold<double>(
      0,
      (sum, r) => sum + (r.isCredit ? r.amountMyr : -r.amountMyr),
    );
    expect(dash.wallet.availableBalance, closeTo(netTotal, 0.001));
    expect(
      dash.recentActivity.map((a) => (a.title, a.amount, a.isCredit)).toList(),
      receipts.map((r) => (r.merchantName, r.amountMyr, r.isCredit)).toList(),
    );

    const signedIn = AuthUser(
      id: 'demo-user-9',
      displayName: 'Aina Rahman',
      icNumber: '950505139999',
      icNumberMasked: '••••••-••-9999',
      email: 'aina@example.invalid',
      accountState: AccountState.active,
    );
    final auth = FakeAuthRepository(initialUser: signedIn);
    final profileRepo = FakeProfileRepository(
      currentUserProvider: () => auth.currentUserSync,
    );
    final profile = await profileRepo.getProfile(userId: signedIn.id);
    expect(profile.icNumberMasked, '••••••-••-9999');
    expect(profile.icNumberMasked, isNot('000000-00-0000'));

    final alerts = await FakeNotificationRepository().listNotifications();
    expect(alerts, hasLength(2));
    for (final alert in alerts) {
      final combined = '${alert.title} ${alert.body}'.toLowerCase();
      expect(combined.contains('plugin'), isFalse);
      expect(combined.contains('database'), isFalse);
    }
  });
}

class _StubVideoController extends HelpVideoController {
  @override
  bool get isInitialized => true;

  @override
  bool get isPlaying => false;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get duration => const Duration(seconds: 30);

  @override
  double get aspectRatio => 16 / 9;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration target) async {}

  @override
  Widget buildVideoView() => const SizedBox.shrink();
}
