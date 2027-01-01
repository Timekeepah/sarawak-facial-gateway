import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_state.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';

Uint8List _sampleJpeg() {
  final image = img.Image(width: 120, height: 120);
  img.fill(image, color: img.ColorRgb8(180, 120, 90));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

void main() {
  group('FaceScanBloc', () {
    final sampleBytes = _sampleJpeg();

    blocTest<FaceScanBloc, FaceScanState>(
      'stays on same pose with mapped message when capture is refused',
      build: () => FaceScanBloc(
        repository: FakeFaceEnrolmentRepository(
          nextCaptureResult: const BiometricCaptureResult(
            captureStatus: 'MULTIPLE_FACES',
            positionsComplete: [],
            templatesAccepted: 0,
            requiredPositions: ['front', 'right', 'left'],
          ),
        ),
      ),
      act: (bloc) async {
        bloc.add(const FaceScanConsentToggled(accepted: true));
        bloc.add(const FaceScanStarted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
      },
      verify: (bloc) {
        expect(bloc.state.stage, FaceScanStage.capturing);
        expect(bloc.state.currentPose, FacePose.front);
        expect(bloc.state.acceptedPoses, isEmpty);
        expect(
          bloc.state.feedbackMessage,
          'More than one face found. Only you should be in the picture.',
        );
      },
    );

    blocTest<FaceScanBloc, FaceScanState>(
      'completes front, right, left captures and finishes session',
      build: () => FaceScanBloc(repository: FakeFaceEnrolmentRepository()),
      act: (bloc) async {
        bloc.add(const FaceScanConsentToggled(accepted: true));
        bloc.add(const FaceScanStarted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
        await Future<void>.delayed(Duration.zero);
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
        await Future<void>.delayed(Duration.zero);
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const FaceScanCompleted());
      },
      verify: (bloc) {
        expect(bloc.state.stage, FaceScanStage.completed);
        expect(bloc.state.acceptedPoses, ['front', 'right', 'left']);
        expect(bloc.state.nextStep, 'pending_pin');
      },
    );

    test('cancels active session on back-out', () async {
      final repo = FakeFaceEnrolmentRepository();
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FaceScanCancelled());
      await Future<void>.delayed(Duration.zero);

      expect(repo.cancelledSessionIds, ['fake-session-1']);
      expect(bloc.state.stage, FaceScanStage.consent);
    });

    test('blocks starting session before consent is accepted', () async {
      final repo = FakeFaceEnrolmentRepository();
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanStarted());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.stage, FaceScanStage.consent);
      expect(repo.preparedPurposes, isEmpty);
      expect(FaceScanMessages.consentText, contains('encrypted numeric'));
    });

    test('422 pose_mismatch stays on the same pose with exact copy', () async {
      final repo = FakeFaceEnrolmentRepository(
        nextCaptureResult: const BiometricCaptureResult(
          captureStatus: 'POSE_MISMATCH',
          positionsComplete: [],
          templatesAccepted: 0,
          requiredPositions: ['front', 'right', 'left'],
        ),
      );
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.stage, FaceScanStage.capturing);
      expect(bloc.state.currentPose, FacePose.front);
      expect(bloc.state.acceptedPoses, isEmpty);
      expect(
        bloc.state.feedbackMessage,
        'Turn your head the way the picture shows and try again.',
      );
    });

    test('calls sfg_start_enrolment once per attempt before first /biometric/session', () async {
      final repo = FakeFaceEnrolmentRepository();
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted(purpose: BiometricPurpose.enrol));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FaceScanRestartRequested());
      await Future<void>.delayed(Duration.zero);

      expect(repo.preparedPurposes, [BiometricPurpose.enrol]);
      expect(repo.callOrder, [
        'sfg_start_enrolment',
        '/biometric/session',
        '/biometric/session',
      ]);
    });

    test('calls sfg_start_face_reenrolment first for existing account re-enrolment', () async {
      final repo = FakeFaceEnrolmentRepository();
      final bloc = FaceScanBloc(
        repository: repo,
        purpose: BiometricPurpose.reenrol,
      );
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted(purpose: BiometricPurpose.reenrol));
      await Future<void>.delayed(Duration.zero);

      expect(repo.callOrder, [
        'sfg_start_face_reenrolment',
        '/biometric/session',
      ]);
    });

    test('completion error/timeout re-reads profile_state and succeeds when already pending_pin', () async {
      final repo = FakeFaceEnrolmentRepository(
        nextCompleteError: FaceScanException(
          FaceScanMessages.unreachable(isTimeout: true),
        ),
        simulatedProfileStateOnRead: 'pending_pin',
      );
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted());
      await Future<void>.delayed(Duration.zero);
      for (var i = 0; i < 3; i++) {
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
        await Future<void>.delayed(Duration.zero);
      }
      bloc.add(const FaceScanCompleted());
      await Future<void>.delayed(Duration.zero);

      expect(repo.callOrder, contains('readProfileState'));
      expect(bloc.state.stage, FaceScanStage.completed);
      expect(bloc.state.nextStep, 'pending_pin');
    });

    test('422 identity_not_confirmed on completion asks to retake all three when still pending_face', () async {
      final repo = FakeFaceEnrolmentRepository(
        nextCompleteError: FaceScanException(
          FaceScanMessages.fromHttpError(
            statusCode: 422,
            errorCode: 'identity_not_confirmed',
          ),
        ),
        simulatedProfileStateOnRead: 'pending_face',
      );
      final bloc = FaceScanBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const FaceScanConsentToggled(accepted: true));
      bloc.add(const FaceScanStarted());
      await Future<void>.delayed(Duration.zero);
      for (var i = 0; i < 3; i++) {
        bloc.add(FaceScanFrameCaptured(rawImageBytes: sampleBytes));
        await Future<void>.delayed(Duration.zero);
      }
      bloc.add(const FaceScanCompleted());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.stage, FaceScanStage.error);
      expect(bloc.state.requiresNewSession, isTrue);
      expect(
        bloc.state.feedbackMessage,
        'Retake all three pictures with the same person.',
      );
    });
  });
}
