import 'dart:typed_data';

import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live [FaceEnrolmentRepository] combining Supabase RPCs and `/biometric/*`.
///
/// Calls `sfg_start_enrolment` / `sfg_start_face_reenrolment` and
/// `sfg_complete_face_enrolment` (never any dev shortcut functions).
class LiveFaceEnrolmentRepository implements FaceEnrolmentRepository {
  LiveFaceEnrolmentRepository({
    required this._supabaseClient,
    required this._apiClient,
  });

  final SupabaseClient _supabaseClient;
  final BiometricApiClient _apiClient;

  @override
  Future<BiometricSession> startSession(BiometricPurpose purpose) async {
    final rpcName = purpose == BiometricPurpose.reenrol
        ? 'sfg_start_face_reenrolment'
        : 'sfg_start_enrolment';
    await _supabaseClient.rpc<void>(rpcName);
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
    final result = await _apiClient.complete(session);

    try {
      await _supabaseClient.rpc<void>('sfg_complete_face_enrolment');
    } on PostgrestException catch (error) {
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
      if (text.contains('enrolment_not_ready')) {
        // Per CONTRACT.md section 5: treat as success when profile is already
        // `pending_pin` or `active`.
        final alreadyAdvanced = await _isProfileAlreadyAdvanced();
        if (alreadyAdvanced) {
          return result;
        }
      }
      rethrow;
    }

    return result;
  }

  @override
  Future<void> cancelSession(BiometricSession session) {
    return _apiClient.cancel(session);
  }

  @override
  Future<BiometricStatusResult> getStatus() {
    return _apiClient.getStatus();
  }

  Future<bool> _isProfileAlreadyAdvanced() async {
    final userId = _supabaseClient.auth.currentUser?.id;
    if (userId == null) {
      return false;
    }
    try {
      final row = await _supabaseClient
          .from('profiles')
          .select('profile_state')
          .eq('id', userId)
          .single();
      final state = row['profile_state'] as String?;
      return state == 'pending_pin' || state == 'active';
    } catch (_) {
      return false;
    }
  }
}
