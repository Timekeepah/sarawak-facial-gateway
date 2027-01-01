import 'dart:typed_data';

import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

/// In-memory fake face enrolment repository for tests and offline UI demos.
class FakeFaceEnrolmentRepository implements FaceEnrolmentRepository {
  FakeFaceEnrolmentRepository({
    this.nextCaptureResult,
    this.nextCompleteError,
    this.simulatedProfileStateOnRead,
    this.onComplete,
    this.onCancel,
  });

  /// Optional scripted refusal/result returned by the next [submitCapture] call.
  BiometricCaptureResult? nextCaptureResult;

  /// Optional scripted error/timeout thrown by the next [completeSession] call.
  Exception? nextCompleteError;

  /// Optional `profiles.profile_state` returned by [readProfileState].
  String? simulatedProfileStateOnRead;

  final void Function(BiometricPurpose purpose)? onComplete;
  final void Function(String sessionId)? onCancel;

  int _sessionCounter = 0;
  BiometricSession? _activeSession;
  final Set<String> _acceptedPoses = <String>{};
  final List<BiometricPurpose> preparedPurposes = <BiometricPurpose>[];
  final List<String> cancelledSessionIds = <String>[];
  final List<String> callOrder = <String>[];
  int submittedFrameCount = 0;
  int? lastFrameByteLength;

  @override
  Future<void> prepareEnrolmentAttempt(BiometricPurpose purpose) async {
    preparedPurposes.add(purpose);
    callOrder.add(
      purpose == BiometricPurpose.reenrol
          ? 'sfg_start_face_reenrolment'
          : 'sfg_start_enrolment',
    );
  }

  @override
  Future<BiometricSession> startSession(BiometricPurpose purpose) async {
    callOrder.add('/biometric/session');
    _sessionCounter++;
    _acceptedPoses.clear();
    final session = BiometricSession(
      sessionId: 'fake-session-$_sessionCounter',
      nonce: 'fake-nonce-$_sessionCounter',
      purpose: purpose,
      requiredPositions: const ['front', 'right', 'left'],
      positionsComplete: const [],
      expiresAt: DateTime.now().add(const Duration(minutes: 15)),
    );
    _activeSession = session;
    return session;
  }

  @override
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  }) async {
    if (_activeSession?.sessionId != session.sessionId) {
      throw FaceScanException(
        FaceScanMessages.fromHttpError(
          statusCode: 404,
          errorCode: 'session_not_found',
        ),
      );
    }

    submittedFrameCount++;
    lastFrameByteLength = jpegBytes.length;

    final scripted = nextCaptureResult;
    if (scripted != null) {
      nextCaptureResult = null;
      return scripted;
    }

    _acceptedPoses.add(pose.id);
    return BiometricCaptureResult(
      captureStatus: 'CAPTURE_READY',
      livenessStatus: 'PAD_LIVE',
      positionsComplete: List<String>.unmodifiable(_acceptedPoses),
      templatesAccepted: _acceptedPoses.length,
      requiredPositions: const ['front', 'right', 'left'],
    );
  }

  @override
  Future<BiometricCompleteResult> completeSession(
    BiometricSession session,
  ) async {
    final scriptedError = nextCompleteError;
    if (scriptedError != null) {
      nextCompleteError = null;
      throw scriptedError;
    }
    if (_acceptedPoses.length < 3) {
      throw FaceScanException(
        FaceScanMessages.fromHttpError(
          statusCode: 422,
          errorCode: 'insufficient_templates',
        ),
      );
    }
    final purpose = session.purpose;
    _activeSession = null;
    onComplete?.call(purpose);
    return BiometricCompleteResult(
      enrolmentStatus: 'ENROLMENT_COMPLETED',
      templateStatus: 'ACTIVE',
      templatesStored: _acceptedPoses.length,
      nextStep: purpose == BiometricPurpose.reenrol
          ? 'dashboard'
          : 'pending_pin',
    );
  }

  @override
  Future<void> cancelSession(BiometricSession session) async {
    cancelledSessionIds.add(session.sessionId);
    if (_activeSession?.sessionId == session.sessionId) {
      _activeSession = null;
    }
    onCancel?.call(session.sessionId);
  }

  @override
  Future<BiometricStatusResult> getStatus() async {
    return BiometricStatusResult(
      templatesStored: _acceptedPoses.length,
      templateStatus: _acceptedPoses.length >= 3 ? 'ACTIVE' : null,
      enrolmentStatus: _acceptedPoses.length >= 3
          ? 'ENROLMENT_COMPLETED'
          : 'PENDING',
      positionsComplete: List<String>.unmodifiable(_acceptedPoses),
      requiredPositions: const ['front', 'right', 'left'],
    );
  }

  @override
  Future<String?> readProfileState() async {
    callOrder.add('readProfileState');
    return simulatedProfileStateOnRead;
  }
}
