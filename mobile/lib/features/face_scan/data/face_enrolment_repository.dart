import 'dart:typed_data';

import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

/// Repository contract orchestrating consent, `/biometric/*`, and DB completion.
abstract interface class FaceEnrolmentRepository {
  /// Calls `sfg_start_enrolment` (new account) or `sfg_start_face_reenrolment`
  /// (existing account) strictly once per attempt before the first
  /// `/biometric/session`.
  Future<void> prepareEnrolmentAttempt(BiometricPurpose purpose);

  /// Opens a `/biometric/session` on the face service.
  Future<BiometricSession> startSession(BiometricPurpose purpose);

  /// Submits one upright JPEG frame (`<= 400 KB`) for [pose].
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  });

  /// Calls `/biometric/complete` and then `sfg_complete_face_enrolment()`.
  ///
  /// On completion error or timeout, implementations re-read `profile_state`
  /// before failing because the transition may already have committed.
  Future<BiometricCompleteResult> completeSession(BiometricSession session);

  /// Best-effort cancel (`POST /biometric/cancel`) when backing out.
  Future<void> cancelSession(BiometricSession session);

  /// Queries `/biometric/status` to inspect saved poses on resume.
  Future<BiometricStatusResult> getStatus();

  /// Reads the caller's current `profiles.profile_state` (`pending_face`,
  /// `pending_pin`, `pending_review`, `active`, `suspended`, or `null`).
  Future<String?> readProfileState();
}
