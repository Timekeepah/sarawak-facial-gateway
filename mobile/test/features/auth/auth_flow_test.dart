import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';

Uint8List _sampleJpeg() {
  final image = img.Image(width: 120, height: 120);
  img.fill(image, color: img.ColorRgb8(180, 120, 90));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

AppDependencies _buildDeps(AuthRepository authRepo) {
  return AppDependencies(
    config: const AppConfig(
      supabaseUrl: '',
      supabasePublishableKey: '',
      faceApiBaseUrl: '',
      environment: 'test',
    ),
    authRepository: authRepo,
    faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
    dashboardRepository: FakeDashboardRepository(),
    kioskRepository: FakeKioskRepository(),
    locationService: FakeLocationService(),
    profileRepository: FakeProfileRepository(),
    mediaPickerService: FakeMediaPickerService(),
    receiptRepository: FakeReceiptRepository(),
    notificationRepository: FakeNotificationRepository(),
    localNotificationService: FakeLocalNotificationService(),
    serverAddressStore: InMemoryServerAddressStore(),
  );
}

void main() {
  testWidgets(
    'F2 full onboarding: register -> consent -> 3 poses -> PIN -> review -> dashboard',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final authRepo = FakeAuthRepository();
      final deps = _buildDeps(authRepo);
      addTearDown(deps.dispose);
      final sample = _sampleJpeg();

      await tester.pumpWidget(
        SfgApp(
          dependencies: deps,
          cameraControllerFactory: () =>
              FakeCameraCaptureController(sampleImageBytes: sample),
        ),
      );
      await tester.pumpAndSettle();

      // Welcome -> Register.
      await _tapVisible(
        tester,
        find.byKey(const Key('welcome_register_button')),
      );
      await tester.enterText(
        find.byKey(const Key('register_name_field')),
        'Demo Learner',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'learner@example.invalid',
      );
      await tester.enterText(
        find.byKey(const Key('register_ic_field')),
        '000000-00-1234',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'StrongPass123',
      );
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_field')),
        'StrongPass123',
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('register_submit_button')),
      );

      // Lands on Face Scan consent.
      expect(find.byKey(const Key('face_scan_consent_text')), findsOneWidget);
      await _tapVisible(
        tester,
        find.byKey(const Key('face_scan_consent_checkbox')),
      );
      await _tapVisible(
        tester,
        find.byKey(const Key('face_scan_consent_continue')),
      );

      // Capture front, right, left.
      final captureBtn = find.byKey(const Key('face_scan_capture_button'));
      for (var i = 0; i < 3; i++) {
        await _tapVisible(tester, captureBtn);
      }

      // Finish face scan -> lands on Set PIN.
      final finishBtn = find.byKey(const Key('face_scan_complete_button'));
      await tester.ensureVisible(finishBtn);
      await tester.pump();
      await tester.tap(finishBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('set_pin_dots')), findsOneWidget);
      for (final digit in ['4', '8', '2', '9', '1', '7']) {
        await _tapVisible(tester, find.byKey(Key('pin_key_$digit')));
      }
      await _tapVisible(tester, find.byKey(const Key('set_pin_submit_button')));
      for (final digit in ['4', '8', '2', '9', '1', '7']) {
        await _tapVisible(tester, find.byKey(Key('pin_key_$digit')));
      }
      await _tapVisible(tester, find.byKey(const Key('set_pin_submit_button')));

      // Review & activate -> Dashboard (active).
      expect(find.byKey(const Key('review_activate_button')), findsOneWidget);
      await _tapVisible(tester, find.byKey(const Key('review_terms_checkbox')));
      await _tapVisible(
        tester,
        find.byKey(const Key('review_activate_button')),
      );

      expect(find.byKey(const Key('dashboard_balance_text')), findsOneWidget);
      final user = await authRepo.currentUser();
      expect(user?.accountState, AccountState.active);
    },
  );

  testWidgets('suspended user sees exact message and no wallet data', (
    WidgetTester tester,
  ) async {
    final authRepo = FakeAuthRepository(
      initialUser: const AuthUser(
        id: 'susp-1',
        displayName: 'Suspended Demo',
        icNumber: '000000000001',
        icNumberMasked: '••••••-••-0001',
        accountState: AccountState.suspended,
      ),
    );
    final deps = _buildDeps(authRepo);
    addTearDown(deps.dispose);

    await tester.pumpWidget(SfgApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(
      find.text('Your account is suspended. Contact the SFG administrator.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('dashboard_balance_text')), findsNothing);
  });

  testWidgets('resumes pending_pin user directly at Set PIN screen', (
    WidgetTester tester,
  ) async {
    final authRepo = FakeAuthRepository(
      initialUser: const AuthUser(
        id: 'pin-1',
        displayName: 'Pending Pin Demo',
        icNumber: '000000000002',
        icNumberMasked: '••••••-••-0002',
        accountState: AccountState.pendingPin,
      ),
    );
    final deps = _buildDeps(authRepo);
    addTearDown(deps.dispose);

    await tester.pumpWidget(SfgApp(dependencies: deps));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('set_pin_dots')), findsOneWidget);
  });

  testWidgets('resumes pending_review user directly at Review screen', (
    WidgetTester tester,
  ) async {
    final authRepo = FakeAuthRepository(
      initialUser: const AuthUser(
        id: 'rev-1',
        displayName: 'Pending Review Demo',
        icNumber: '000000000003',
        icNumberMasked: '••••••-••-0003',
        accountState: AccountState.pendingReview,
      ),
    );
    final deps = _buildDeps(authRepo);
    addTearDown(deps.dispose);

    await tester.pumpWidget(SfgApp(dependencies: deps));
    await tester.pumpAndSettle();

    final activateBtn = find.byKey(const Key('review_activate_button'));
    await tester.scrollUntilVisible(
      activateBtn,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(activateBtn, findsOneWidget);
  });
}
