import 'dart:typed_data';

import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

/// Repository contract orchestrating consent, `/biometric/*`, and DB completion.
abstract interface class FaceEnrolmentRepository {
  /// Records consent in the backend (when live) and opens a `/biometric/session`.
  Future<BiometricSession> startSession(BiometricPurpose purpose);

  /// Submits one upright JPEG frame (`<= 400 KB`) for [pose].
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  });

  /// Calls `/biometric/complete` and then `sfg_complete_face_enrolment()`.
  Future<BiometricCompleteResult> completeSession(BiometricSession session);

  /// Best-effort cancel (`POST /biometric/cancel`) when backing out.
  Future<void> cancelSession(BiometricSession session);

  /// Queries `/biometric/status` to inspect saved poses on resume.
  Future<BiometricStatusResult> getStatus();
}
