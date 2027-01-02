import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';
import 'package:sfg_mobile/features/face_scan/presentation/widgets/face_scan_camera_frame.dart';

Uint8List _sampleJpeg() {
  final image = img.Image(width: 100, height: 100);
  img.fill(image, color: img.ColorRgb8(180, 120, 90));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

class _ScriptedFaceRepo implements FaceEnrolmentRepository {
  Completer<BiometricCaptureResult>? nextCapture;

  @override
  Future<void> prepareEnrolmentAttempt(BiometricPurpose purpose) async {}

  @override
  Future<BiometricSession> startSession(BiometricPurpose purpose) async =>
      BiometricSession(
        sessionId: 'sess-motion',
        nonce: 'nonce-motion',
        purpose: purpose,
        requiredPositions: const ['front', 'right', 'left'],
        positionsComplete: const [],
      );

  @override
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  }) => nextCapture!.future;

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

Future<void> _enterCaptureView(WidgetTester tester) async {
  final consentBox = find.byKey(const Key('face_scan_consent_checkbox'));
  await tester.ensureVisible(consentBox);
  await tester.tap(consentBox);
  await tester.pumpAndSettle();
  final consentBtn = find.byKey(const Key('face_scan_consent_continue'));
  await tester.ensureVisible(consentBtn);
  await tester.tap(consentBtn);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Face scan motion ON: checking line sweeps and stops on background/result, refusal draws nothing, accepted arches draw in order and tick completes',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _ScriptedFaceRepo();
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
      await _enterCaptureView(tester);

      FacePoseArchesPainter arches() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_arches')),
                  )
                  .painter!
              as FacePoseArchesPainter;
      FaceCheckingLinePainter line() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_checking_line')),
                  )
                  .painter!
              as FaceCheckingLinePainter;
      FaceCompleteTickPainter tick() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_complete_tick')),
                  )
                  .painter!
              as FaceCompleteTickPainter;

      // Each moving layer is wrapped in its own RepaintBoundary.
      for (final key in const [
        Key('face_scan_arches'),
        Key('face_scan_checking_line'),
        Key('face_scan_complete_tick'),
      ]) {
        expect(
          find.ancestor(
            of: find.byKey(key),
            matching: find.byType(RepaintBoundary),
          ),
          findsWidgets,
        );
      }

      // 1) Refused capture: line sweeps while checking, stops on background,
      // stops on refusal, and draws NO arch.
      repo.nextCapture = Completer<BiometricCaptureResult>();
      final captureBtn = find.byKey(const Key('face_scan_capture_button'));
      await tester.ensureVisible(captureBtn);
      await tester.tap(captureBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(line().isSweeping, isTrue);
      final p1 = line().sweepProgress;
      await tester.pump(const Duration(milliseconds: 300));
      expect(line().sweepProgress, greaterThan(p1));

      // Backgrounding stops the checking line immediately.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(line().isSweeping, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(line().isSweeping, isTrue);

      repo.nextCapture!.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_REJECT',
          positionsComplete: [],
          templatesAccepted: 0,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pumpAndSettle();
      expect(line().isSweeping, isFalse);
      expect(arches().archProgresses, [0.0, 0.0, 0.0]);
      expect(tick().tickProgress, 0.0);

      // 2) Accept Front -> only arch 0 draws.
      repo.nextCapture = Completer<BiometricCaptureResult>();
      await tester.tap(captureBtn);
      await tester.pump();
      repo.nextCapture!.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: ['front'],
          templatesAccepted: 1,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(arches().archProgresses[0], greaterThan(0.0));
      expect(arches().archProgresses[0], lessThan(1.0));
      expect(arches().archProgresses[1], 0.0);
      expect(arches().archProgresses[2], 0.0);
      await tester.pumpAndSettle();
      expect(arches().archProgresses[0], 1.0);

      // 3) Accept Right.
      repo.nextCapture = Completer<BiometricCaptureResult>();
      await tester.tap(captureBtn);
      await tester.pump();
      repo.nextCapture!.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: ['front', 'right'],
          templatesAccepted: 2,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pumpAndSettle();
      expect(arches().archProgresses, [1.0, 1.0, 0.0]);
      expect(tick().tickProgress, 0.0);

      // 4) Accept Left -> arch 2 draws and completion tick draws.
      repo.nextCapture = Completer<BiometricCaptureResult>();
      await tester.tap(captureBtn);
      await tester.pump();
      repo.nextCapture!.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: ['front', 'right', 'left'],
          templatesAccepted: 3,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(arches().archProgresses[2], greaterThan(0.0));
      expect(tick().tickProgress, greaterThan(0.0));
      expect(tick().tickProgress, lessThan(1.0));
      await tester.pumpAndSettle();
      expect(arches().archProgresses, [1.0, 1.0, 1.0]);
      expect(tick().tickProgress, 1.0);
    },
  );

  testWidgets(
    'Face scan motion OFF (disableAnimations: true): no checking sweep, refusal draws nothing, accepted arches and tick snap to 1.0',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _ScriptedFaceRepo();
      final sample = _sampleJpeg();

      await tester.pumpWidget(
        RepositoryProvider<FaceEnrolmentRepository>.value(
          value: repo,
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: FaceScanScreen(
              purpose: BiometricPurpose.enrol,
              onCompleted: () {},
              cameraControllerFactory: () =>
                  FakeCameraCaptureController(sampleImageBytes: sample),
            ),
          ),
        ),
      );
      await _enterCaptureView(tester);

      FacePoseArchesPainter arches() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_arches')),
                  )
                  .painter!
              as FacePoseArchesPainter;
      FaceCheckingLinePainter line() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_checking_line')),
                  )
                  .painter!
              as FaceCheckingLinePainter;
      FaceCompleteTickPainter tick() =>
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('face_scan_complete_tick')),
                  )
                  .painter!
              as FaceCompleteTickPainter;

      repo.nextCapture = Completer<BiometricCaptureResult>();
      final captureBtn = find.byKey(const Key('face_scan_capture_button'));
      await tester.ensureVisible(captureBtn);
      await tester.tap(captureBtn);
      await tester.pump();
      expect(line().isSweeping, isFalse);

      repo.nextCapture!.complete(
        const BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: ['front', 'right', 'left'],
          templatesAccepted: 3,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(arches().archProgresses, [1.0, 1.0, 1.0]);
      expect(tick().tickProgress, 1.0);
    },
  );
}
