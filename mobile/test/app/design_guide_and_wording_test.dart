import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/presentation/login_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/register_screen.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';

Uint8List _sampleJpeg() {
  final image = img.Image(width: 100, height: 100);
  img.fill(image, color: img.ColorRgb8(180, 120, 90));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

class _DelayedCaptureRepo implements FaceEnrolmentRepository {
  final Completer<BiometricCaptureResult> gate = Completer();

  @override
  Future<void> prepareEnrolmentAttempt(BiometricPurpose purpose) async {}

  @override
  Future<BiometricSession> startSession(BiometricPurpose purpose) async {
    return BiometricSession(
      sessionId: 'sess-1',
      nonce: 'nonce-1',
      purpose: purpose,
      requiredPositions: const ['front', 'right', 'left'],
      positionsComplete: const [],
    );
  }

  @override
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  }) => gate.future;

  @override
  Future<BiometricCompleteResult> completeSession(
    BiometricSession session,
  ) async => const BiometricCompleteResult(
    enrolmentStatus: 'ENROLMENT_COMPLETED',
    templateStatus: 'ACTIVE',
    templatesStored: 3,
    nextStep: 'pending_pin',
  );

  @override
  Future<void> cancelSession(BiometricSession session) async {}

  @override
  Future<BiometricStatusResult> getStatus() async =>
      const BiometricStatusResult(
        templatesStored: 0,
        templateStatus: null,
        enrolmentStatus: 'PENDING',
        positionsComplete: [],
        requiredPositions: ['front', 'right', 'left'],
      );

  @override
  Future<String?> readProfileState() async => null;
}

void main() {
  testWidgets(
    'Login screen uses exact wording, Show/Hide toggle, and Forgot password sheet',
    (tester) async {
      final authRepo = FakeAuthRepository();
      final authBloc = AuthBloc(authRepository: authRepo);
      addTearDown(() {
        authBloc.close();
        authRepo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('WELCOME BACK'), findsNothing);
      final headerTitle = tester.widget<Text>(find.text('Log in').first);
      expect(headerTitle.style?.fontSize, greaterThanOrEqualTo(19));
      expect(headerTitle.style?.fontWeight?.value, greaterThanOrEqualTo(700));
      expect(headerTitle.style?.color, AppColors.paper);
      expect(AppColors.door, const Color(0xFFEA580C));
      expect(
        find.text('Enter your registered IC number and password.'),
        findsOneWidget,
      );
      expect(find.text('000000-00-0000'), findsOneWidget);
      expect(find.text('Show'), findsOneWidget);
      expect(find.textContaining('family wallet'), findsNothing);

      await tester.tap(find.byKey(const Key('login_password_toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Hide'), findsOneWidget);

      final forgotBtn = find.byKey(const Key('login_forgot_password_button'));
      await tester.ensureVisible(forgotBtn);
      await tester.tap(forgotBtn);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Password reset is not available yet. Ask SFG counter staff for '
          'help with your account.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Register screen shows exact wording and ticks all 4 password rules live',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final authRepo = FakeAuthRepository();
      final authBloc = AuthBloc(authRepository: authRepo);
      addTearDown(() {
        authBloc.close();
        authRepo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const RegisterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your details'), findsOneWidget);
      expect(
        find.text(
          'Use your legal details. Your 12-digit IC becomes your private '
          'login identifier.',
        ),
        findsOneWidget,
      );
      expect(find.text('Full legal name'), findsOneWidget);
      expect(find.text('8 to 72 characters'), findsOneWidget);

      final submitBtn = find.byKey(const Key('register_submit_button'));
      expect(tester.widget<FilledButton>(submitBtn).onPressed, isNull);

      // Initially no rules are ticked.
      expect(
        find.descendant(
          of: find.byKey(const Key('pw_rule_length')),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );

      // Enter valid password matching all rules except confirm.
      final pwField = find.byKey(const Key('register_password_field'));
      await tester.ensureVisible(pwField);
      await tester.enterText(pwField, 'StrongPass1');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const Key('pw_rule_length')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('pw_rule_case')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('pw_rule_number')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('pw_rule_match')),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      expect(tester.widget<FilledButton>(submitBtn).onPressed, isNull);

      // Confirm password ticks the 4th rule in success green and enables submit.
      await tester.enterText(
        find.byKey(const Key('register_confirm_password_field')),
        'StrongPass1',
      );
      await tester.pump();
      final matchCheck = find.descendant(
        of: find.byKey(const Key('pw_rule_match')),
        matching: find.byIcon(Icons.check),
      );
      expect(matchCheck, findsOneWidget);
      expect(tester.widget<FilledButton>(submitBtn).onPressed, isNotNull);
    },
  );

  testWidgets(
    'AppShell uses bottom bar below 600 dp and labelled NavigationRail from 600 dp',
    (tester) async {
      final deps = AppDependencies.fake(
        const AppConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          faceApiBaseUrl: '',
          environment: 'test',
        ),
      );
      addTearDown(deps.dispose);

      // Narrow width: 360 dp -> bottom NavigationBar.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(SfgApp(dependencies: deps));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('welcome_login_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_ic_field')),
        '000000-00-0001',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'demo-pass',
      );
      final loginBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(loginBtn);
      await tester.tap(loginBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
      expect(find.byKey(const Key('app_nav_rail')), findsNothing);

      // Wide width: 600 dp -> labelled NavigationRail.
      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_nav_rail')), findsOneWidget);
      expect(find.byKey(const Key('app_bottom_nav')), findsNothing);
    },
  );

  testWidgets(
    'FaceScanScreen shows Checking face and liveness... outside preview and disables capture button',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _DelayedCaptureRepo();
      final sample = _sampleJpeg();

      await tester.pumpWidget(
        RepositoryProvider<FaceEnrolmentRepository>.value(
          value: repo,
          child: MaterialApp(
            theme: AppTheme.light,
            home: FaceScanScreen(
              purpose: BiometricPurpose.enrol,
              onCompleted: () {},
              cameraControllerFactory: () =>
                  FakeCameraCaptureController(sampleImageBytes: sample),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final consentBox = find.byKey(const Key('face_scan_consent_checkbox'));
      await tester.ensureVisible(consentBox);
      await tester.tap(consentBox);
      await tester.pumpAndSettle();
      final consentBtn = find.byKey(const Key('face_scan_consent_continue'));
      await tester.ensureVisible(consentBtn);
      await tester.tap(consentBtn);
      await tester.pumpAndSettle();

      // Progress chips show Front, Right, Left.
      expect(find.text('Front'), findsOneWidget);
      expect(find.text('Right'), findsOneWidget);
      expect(find.text('Left'), findsOneWidget);

      final captureBtn = find.byKey(const Key('face_scan_capture_button'));
      await tester.ensureVisible(captureBtn);
      await tester.tap(captureBtn);
      await tester.pump();

      expect(
        find.byKey(const Key('face_scan_checking_status')),
        findsOneWidget,
      );
      expect(find.text('Checking face and liveness...'), findsOneWidget);
      expect(tester.widget<FilledButton>(captureBtn).onPressed, isNull);

      // Finish pending future cleanly so teardown has no stray work.
      repo.gate.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: ['front'],
          templatesAccepted: 1,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Login and Register scale cleanly at textScale 1.3 and 360 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final authRepo = FakeAuthRepository();
    final authBloc = AuthBloc(authRepository: authRepo);
    addTearDown(() {
      authBloc.close();
      authRepo.dispose();
    });

    for (final screen in const [LoginScreen(), RegisterScreen()]) {
      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 800),
                textScaler: TextScaler.linear(1.3),
              ),
              child: screen,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
  });
}
