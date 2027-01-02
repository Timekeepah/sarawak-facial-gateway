import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

/// User-facing guidance returned from the centralized message table.
class FaceScanFeedback extends Equatable {
  const FaceScanFeedback({
    required this.code,
    required this.message,
    this.requiresNewSession = false,
    this.requiresSignIn = false,
  });

  final String code;
  final String message;
  final bool requiresNewSession;
  final bool requiresSignIn;

  @override
  List<Object?> get props => [
    code,
    message,
    requiresNewSession,
    requiresSignIn,
  ];
}

/// Exception thrown by face service calls with a safe user-facing message.
class FaceScanException implements Exception {
  const FaceScanException(this.feedback);

  final FaceScanFeedback feedback;

  String get message => feedback.message;
  String get code => feedback.code;

  @override
  String toString() => feedback.message;
}

/// Single lookup table for all face-service messages (CONTRACT.md section 6).
///
/// New server guidance codes (for example head-turn prompts) can be added here
/// in one place, and unknown answers fall back safely without exposing raw
/// internals or stack traces.
abstract final class FaceScanMessages {
  static const String consentText =
      'This university prototype sends camera frames to the SFG face service '
      'to identify you at participating kiosks. We use an encrypted numeric '
      'face template. It can be stored on the service computer and in the '
      'database, including incomplete attempts on the computer. Re-enrolment '
      'replaces the active template. Earlier versions may remain stored. We '
      'do not keep a permanent camera picture.';

  static const String fallbackUnknownMessage =
      'This capture could not be accepted. Adjust your position or lighting '
      'and try again.';

  static const String networkUnreachableMessage =
      'Face service could not be reached. Check the connection and the '
      'server address.';

  static const String invalidPictureMessage =
      'That picture could not be used. Try again.';

  static const String serviceUnavailableMessage =
      'Face service is unavailable. Please try again later.';

  static const String captureNotSecuredMessage =
      'Your capture could not be secured. Try again.';

  static const String sessionEndedMessage =
      'This enrolment session ended. Start again.';

  static const String signInAgainMessage = 'Sign in again to continue.';

  static const String incompleteTemplatesMessage =
      'Record all three positions first.';

  static const String poseMismatchMessage =
      'Turn your head the way the picture shows and try again.';

  static const String identityNotConfirmedMessage =
      'Retake all three pictures with the same person.';

  /// Canonical mapping of capture, liveness, and HTTP error codes to user copy.
  static const Map<String, String> byCode = {
    // Capture statuses (HTTP 200 refusals)
    'NO_FACE': 'No face found. Centre your face in the frame and try again.',
    'MULTIPLE_FACES':
        'More than one face found. Only you should be in the picture.',
    'INVALID_CAPTURE':
        'That picture could not be used. Improve the light and try again.',
    'POSE_MISMATCH': poseMismatchMessage,
    'CAMERA_ERROR': 'Camera problem. Check camera permission and try again.',

    // Liveness statuses (HTTP 200 refusals)
    'PAD_REJECT':
        'We could not confirm a live face. Use your own face, not a photo or '
        'a screen.',
    'PAD_UNCERTAIN':
        'Not sure this is a live face. Hold still in good light and try again.',
    'PAD_ERROR': 'The liveness check failed. Try again.',

    // HTTP error codes
    'authentication_required': signInAgainMessage,
    'session_not_found': sessionEndedMessage,
    'invalid_capture': invalidPictureMessage,
    'invalid_media_type': invalidPictureMessage,
    'pose_mismatch': poseMismatchMessage,
    'identity_not_confirmed': identityNotConfirmedMessage,
    'insufficient_templates': incompleteTemplatesMessage,
    'capture_not_stored': captureNotSecuredMessage,
    'capture_not_secured': captureNotSecuredMessage,
    'models_unavailable': serviceUnavailableMessage,
    'template_upload_failed': serviceUnavailableMessage,
    'template_persistence_unavailable': serviceUnavailableMessage,
    'identity_verification_unavailable': serviceUnavailableMessage,

    // Transport / timeout
    'service_unreachable': networkUnreachableMessage,
    'timeout': networkUnreachableMessage,

    // Database completion step
    'face_enrolment_incomplete':
        'Fewer than three face poses were saved. Please scan your face again.',
  };

  /// Maps a capture result returned with HTTP 200 into user guidance.
  static FaceScanFeedback fromCaptureResult(BiometricCaptureResult result) {
    final captureCode = result.captureStatus.trim();
    if (captureCode.isNotEmpty && captureCode != 'CAPTURE_READY') {
      final mapped = byCode[captureCode];
      if (mapped != null) {
        return FaceScanFeedback(code: captureCode, message: mapped);
      }
      return _fallbackForUnknown(captureCode, result.serverMessage);
    }

    final livenessCode = result.livenessStatus?.trim() ?? '';
    if (livenessCode.isNotEmpty && livenessCode != 'PAD_LIVE') {
      final mapped = byCode[livenessCode];
      if (mapped != null) {
        return FaceScanFeedback(code: livenessCode, message: mapped);
      }
      return _fallbackForUnknown(livenessCode, result.serverMessage);
    }

    final diagnostic = result.diagnosticCode?.trim() ?? '';
    if (diagnostic.isNotEmpty && byCode.containsKey(diagnostic)) {
      return FaceScanFeedback(code: diagnostic, message: byCode[diagnostic]!);
    }

    return _fallbackForUnknown(
      diagnostic.isNotEmpty ? diagnostic : 'unknown_capture_response',
      result.serverMessage,
    );
  }

  /// Maps an HTTP error status code + body into user guidance.
  static FaceScanFeedback fromHttpError({
    required int statusCode,
    String? errorCode,
    String? serverMessage,
  }) {
    final normalizedCode = errorCode?.trim() ?? '';
    final lowerCode = normalizedCode.toLowerCase();
    final mapped = byCode[normalizedCode] ?? byCode[lowerCode];
    if (normalizedCode.isNotEmpty && mapped != null) {
      return FaceScanFeedback(
        code: normalizedCode,
        message: mapped,
        requiresNewSession:
            statusCode == 404 ||
            lowerCode == 'session_not_found' ||
            lowerCode == 'identity_not_confirmed',
        requiresSignIn:
            statusCode == 401 || lowerCode == 'authentication_required',
      );
    }

    if (statusCode == 401) {
      return const FaceScanFeedback(
        code: 'authentication_required',
        message: signInAgainMessage,
        requiresSignIn: true,
      );
    }
    if (statusCode == 404) {
      return const FaceScanFeedback(
        code: 'session_not_found',
        message: sessionEndedMessage,
        requiresNewSession: true,
      );
    }
    if (statusCode == 413 || statusCode == 415 || statusCode == 422) {
      return FaceScanFeedback(
        code: normalizedCode.isNotEmpty ? normalizedCode : 'invalid_capture',
        message: invalidPictureMessage,
      );
    }
    if (statusCode == 500) {
      return FaceScanFeedback(
        code: normalizedCode.isNotEmpty ? normalizedCode : 'capture_not_stored',
        message: captureNotSecuredMessage,
      );
    }
    if (statusCode == 503) {
      return FaceScanFeedback(
        code: normalizedCode.isNotEmpty ? normalizedCode : 'models_unavailable',
        message: serviceUnavailableMessage,
      );
    }

    return _fallbackForUnknown(
      normalizedCode.isNotEmpty ? normalizedCode : 'http_$statusCode',
      serverMessage,
    );
  }

  /// Maps a network error or timeout into the standard unreachable message.
  static FaceScanFeedback unreachable({bool isTimeout = false}) {
    return FaceScanFeedback(
      code: isTimeout ? 'timeout' : 'service_unreachable',
      message: networkUnreachableMessage,
    );
  }

  static FaceScanFeedback _fallbackForUnknown(
    String code,
    String? serverMessage,
  ) {
    final cleaned = _sanitizeServerMessage(serverMessage);
    return FaceScanFeedback(
      code: code,
      message: cleaned ?? fallbackUnknownMessage,
    );
  }

  static String? _sanitizeServerMessage(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > 160) {
      return null;
    }
    // Reject anything resembling HTML, JSON blobs, or stack traces.
    if (trimmed.contains('{') ||
        trimmed.contains('<') ||
        trimmed.contains('\n') ||
        trimmed.toLowerCase().contains('exception') ||
        trimmed.toLowerCase().contains('traceback')) {
      return null;
    }
    return trimmed;
  }
}
