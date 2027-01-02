import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

void main() {
  group('FaceScanMessages', () {
    test('maps every CONTRACT.md section 6.1 capture and liveness status', () {
      const cases = {
        'NO_FACE':
            'No face found. Centre your face in the frame and try again.',
        'MULTIPLE_FACES':
            'More than one face found. Only you should be in the picture.',
        'INVALID_CAPTURE':
            'That picture could not be used. Improve the light and try again.',
        'CAMERA_ERROR':
            'Camera problem. Check camera permission and try again.',
        'PAD_REJECT':
            'We could not confirm a live face. Use your own face, not a photo '
            'or a screen.',
        'PAD_UNCERTAIN':
            'Not sure this is a live face. Hold still in good light and try '
            'again.',
        'PAD_ERROR': 'The liveness check failed. Try again.',
      };

      for (final entry in cases.entries) {
        final isLiveness = entry.key.startsWith('PAD_');
        final result = BiometricCaptureResult(
          captureStatus: isLiveness ? 'CAPTURE_READY' : entry.key,
          livenessStatus: isLiveness ? entry.key : null,
          positionsComplete: const [],
          templatesAccepted: 0,
          requiredPositions: const ['front', 'right', 'left'],
        );
        expect(FaceScanMessages.fromCaptureResult(result).message, entry.value);
      }
    });

    test('maps HTTP error codes and marks session/auth flags', () {
      final unauth = FaceScanMessages.fromHttpError(
        statusCode: 401,
        errorCode: 'authentication_required',
      );
      expect(unauth.message, 'Sign in again to continue.');
      expect(unauth.requiresSignIn, isTrue);

      final missingSession = FaceScanMessages.fromHttpError(
        statusCode: 404,
        errorCode: 'session_not_found',
      );
      expect(
        missingSession.message,
        'This enrolment session ended. Start again.',
      );
      expect(missingSession.requiresNewSession, isTrue);

      expect(
        FaceScanMessages.fromHttpError(
          statusCode: 413,
          errorCode: 'invalid_capture',
        ).message,
        'That picture could not be used. Try again.',
      );
      expect(
        FaceScanMessages.fromHttpError(
          statusCode: 422,
          errorCode: 'insufficient_templates',
        ).message,
        'Record all three positions first.',
      );
      expect(
        FaceScanMessages.fromHttpError(
          statusCode: 500,
          errorCode: 'capture_not_secured',
        ).message,
        'Your capture could not be secured. Try again.',
      );
      final unavailable = FaceScanMessages.fromHttpError(
        statusCode: 503,
        errorCode: 'template_upload_failed',
      );
      expect(
        unavailable.message,
        'Face service is unavailable. Please try again later.',
      );
      expect(
        unavailable.message.toLowerCase(),
        isNot(contains('nothing was saved')),
      );

      final poseMismatch = FaceScanMessages.fromHttpError(
        statusCode: 422,
        errorCode: 'pose_mismatch',
      );
      expect(
        poseMismatch.message,
        'Turn your head the way the picture shows and try again.',
      );
      expect(poseMismatch.requiresNewSession, isFalse);

      final identityNotConfirmed = FaceScanMessages.fromHttpError(
        statusCode: 422,
        errorCode: 'identity_not_confirmed',
      );
      expect(
        identityNotConfirmed.message,
        'Retake all three pictures with the same person.',
      );
      expect(identityNotConfirmed.requiresNewSession, isTrue);

      expect(
        FaceScanMessages.unreachable(isTimeout: true).message,
        'Face service could not be reached. Check the connection and the '
        'server address.',
      );
    });

    test(
      'handles unknown future codes safely without leaking stack traces',
      () {
        final cleanPrompt = FaceScanMessages.fromCaptureResult(
          const BiometricCaptureResult(
            captureStatus: 'TURN_HEAD_REQUIRED',
            serverMessage: 'Please turn your head slightly to the right.',
            positionsComplete: [],
            templatesAccepted: 0,
            requiredPositions: ['front', 'right', 'left'],
          ),
        );
        expect(
          cleanPrompt.message,
          'Please turn your head slightly to the right.',
        );

        final noisyError = FaceScanMessages.fromCaptureResult(
          const BiometricCaptureResult(
            captureStatus: 'NEW_INTERNAL_CODE',
            serverMessage:
                'Traceback (most recent call last):\nException: boom',
            positionsComplete: [],
            templatesAccepted: 0,
            requiredPositions: ['front', 'right', 'left'],
          ),
        );
        expect(noisyError.message, FaceScanMessages.fallbackUnknownMessage);
      },
    );
  });
}
