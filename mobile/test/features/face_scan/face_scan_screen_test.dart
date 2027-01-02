import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';

Uint8List _sampleJpeg() {
  final image = img.Image(width: 120, height: 120);
  img.fill(image, color: img.ColorRgb8(180, 120, 90));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows consent, handles refusal on same pose, finishes 3 poses', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeFaceEnrolmentRepository(
      nextCaptureResult: const BiometricCaptureResult(
        captureStatus: 'CAPTURE_READY',
        livenessStatus: 'PAD_REJECT',
        positionsComplete: [],
        templatesAccepted: 0,
        requiredPositions: ['front', 'right', 'left'],
      ),
    );
    var completed = false;
    final sample = _sampleJpeg();

    await tester.pumpWidget(
      RepositoryProvider<FaceEnrolmentRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.light,
          home: FaceScanScreen(
            purpose: BiometricPurpose.enrol,
            onCompleted: () => completed = true,
            cameraControllerFactory: () =>
                FakeCameraCaptureController(sampleImageBytes: sample),
          ),
        ),
      ),
    );

    // Consent text must appear before camera opens.
    expect(find.text(FaceScanMessages.consentText), findsOneWidget);
    await _tapVisible(
      tester,
      find.byKey(const Key('face_scan_consent_checkbox')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('face_scan_consent_continue')),
    );

    // First capture refused by PAD_REJECT -> stays on front pose.
    expect(find.text('Look straight at the camera'), findsOneWidget);
    final captureBtn = find.byKey(const Key('face_scan_capture_button'));
    await _tapVisible(tester, captureBtn);
    expect(
      find.text(
        'We could not confirm a live face. Use your own face, not a photo or '
        'a screen.',
      ),
      findsOneWidget,
    );
    expect(find.text('Look straight at the camera'), findsOneWidget);

    // Accept front, right, left.
    for (var i = 0; i < 3; i++) {
      await _tapVisible(tester, captureBtn);
    }

    final finishBtn = find.byKey(const Key('face_scan_complete_button'));
    expect(finishBtn, findsOneWidget);
    await tester.ensureVisible(finishBtn);
    await tester.pump();
    await tester.tap(finishBtn);
    await tester.pump(const Duration(milliseconds: 100));

    expect(completed, isTrue);
    expect(repo.lastFrameByteLength, lessThanOrEqualTo(400 * 1024));
  });

  testWidgets('cancels session when backing out mid-capture', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeFaceEnrolmentRepository();
    var cancelled = false;
    final sample = _sampleJpeg();

    await tester.pumpWidget(
      RepositoryProvider<FaceEnrolmentRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.light,
          home: FaceScanScreen(
            purpose: BiometricPurpose.enrol,
            onCompleted: () {},
            onCancel: () => cancelled = true,
            cameraControllerFactory: () =>
                FakeCameraCaptureController(sampleImageBytes: sample),
          ),
        ),
      ),
    );

    await _tapVisible(
      tester,
      find.byKey(const Key('face_scan_consent_checkbox')),
    );
    await _tapVisible(
      tester,
      find.byKey(const Key('face_scan_consent_continue')),
    );
    await tester.tap(find.byKey(const Key('face_scan_back_button')));
    await tester.pumpAndSettle();

    expect(cancelled, isTrue);
    expect(repo.cancelledSessionIds, ['fake-session-1']);
  });
}
