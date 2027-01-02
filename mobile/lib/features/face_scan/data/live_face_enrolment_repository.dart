import 'dart:async';
import 'dart:typed_data';

import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live [FaceEnrolmentRepository] combining Supabase RPCs and `/biometric/*`.
///
/// Calls `sfg_start_enrolment` / `sfg_start_face_reenrolment` strictly once per
/// attempt before the first `/biometric/session`, and completes via
/// `sfg_complete_face_enrolment` (never any dev shortcut functions).
class LiveFaceEnrolmentRepository implements FaceEnrolmentRepository {
  LiveFaceEnrolmentRepository({
    required this._supabaseClient,
    required this._apiClient,
  });

  final SupabaseClient _supabaseClient;
  final BiometricApiClient _apiClient;

  @override
  Future<void> prepareEnrolmentAttempt(BiometricPurpose purpose) async {
    final rpcName = purpose == BiometricPurpose.reenrol
        ? 'sfg_start_face_reenrolment'
        : 'sfg_start_enrolment';
    try {
      await _supabaseClient.rpc<void>(rpcName);
    } on PostgrestException catch (error) {
      final text = '${error.message} ${error.details ?? ''} ${error.code ?? ''}'
          .toLowerCase();
      if (text.contains('profile_not_ready_for_enrolment') ||
          text.contains('profile_not_ready_for_reenrolment')) {
        final alreadyPrepared = await _isAlreadyPreparedForFaceScan();
        if (alreadyPrepared) {
          return;
        }
        throw const FaceScanException(
          FaceScanFeedback(
            code: 'profile_not_ready',
            message:
                'Your account is not ready for a face scan right now. '
                'Please sign in again or contact SFG counter staff.',
          ),
        );
      }
      throw const FaceScanException(
        FaceScanFeedback(
          code: 'service_unavailable',
          message: FaceScanMessages.serviceUnavailableMessage,
        ),
      );
    }
  }

  @override
  Future<BiometricSession> startSession(BiometricPurpose purpose) {
    return _apiClient.startSession(purpose);
  }

  @override
  Future<BiometricCaptureResult> submitCapture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  }) {
    return _apiClient.capture(
      session: session,
      pose: pose,
      jpegBytes: jpegBytes,
    );
  }

  @override
  Future<BiometricCompleteResult> completeSession(
    BiometricSession session,
  ) async {
    try {
      final result = await _apiClient.complete(session);
      await _supabaseClient.rpc<void>('sfg_complete_face_enrolment');
      return result;
    } on PostgrestException catch (error) {
      final recovered = await _recoverFromAdvancedProfileState();
      if (recovered != null) {
        return recovered;
      }
      final text = '${error.message} ${error.details ?? ''} ${error.code ?? ''}'
          .toLowerCase();
      if (text.contains('face_enrolment_incomplete')) {
        throw FaceScanException(
          FaceScanFeedback(
            code: 'face_enrolment_incomplete',
            message: FaceScanMessages.byCode['face_enrolment_incomplete']!,
            requiresNewSession: true,
          ),
        );
      }
      throw const FaceScanException(
        FaceScanFeedback(
          code: 'complete_failed',
          message: FaceScanMessages.serviceUnavailableMessage,
        ),
      );
    } on FaceScanException {
      final recovered = await _recoverFromAdvancedProfileState();
      if (recovered != null) {
        return recovered;
      }
      rethrow;
    } on TimeoutException {
      final recovered = await _recoverFromAdvancedProfileState();
      if (recovered != null) {
        return recovered;
      }
      throw FaceScanException(FaceScanMessages.unreachable(isTimeout: true));
    } catch (_) {
      final recovered = await _recoverFromAdvancedProfileState();
      if (recovered != null) {
        return recovered;
      }
      throw FaceScanException(FaceScanMessages.unreachable());
    }
  }

  @override
  Future<void> cancelSession(BiometricSession session) {
    return _apiClient.cancel(session);
  }

  @override
  Future<BiometricStatusResult> getStatus() {
    return _apiClient.getStatus();
  }

  @override
  Future<String?> readProfileState() async {
    final userId = _supabaseClient.auth.currentUser?.id;
    if (userId == null) {
      return null;
    }
    try {
      final row = await _supabaseClient
          .from('profiles')
          .select('profile_state')
          .eq('id', userId)
          .single();
      return row['profile_state'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<BiometricCompleteResult?> _recoverFromAdvancedProfileState() async {
    final state = await readProfileState();
    if (state == 'pending_pin' || state == 'active') {
      return BiometricCompleteResult(
        enrolmentStatus: state == 'active'
            ? 'ENROLMENT_COMPLETED'
            : 'ENROLMENT_STARTED',
        templateStatus: 'ACTIVE',
        templatesStored: 3,
        nextStep: state == 'active' ? 'dashboard' : 'pending_pin',
      );
    }
    return null;
  }

  Future<bool> _isAlreadyPreparedForFaceScan() async {
    final userId = _supabaseClient.auth.currentUser?.id;
    if (userId == null) {
      return false;
    }
    try {
      final row = await _supabaseClient
          .from('profiles')
          .select('profile_state,consent_status')
          .eq('id', userId)
          .single();
      return row['profile_state'] == 'pending_face' &&
          row['consent_status'] == 'CONSENT_GRANTED';
    } catch (_) {
      return false;
    }
  }
}
