import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/core/models/session_epoch.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:sfg_mobile/features/profile/data/avatar_image_processor.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live Supabase implementation of [ProfileRepository] matching `CONTRACT.md` section 5.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository({
    required this._client,
    this._imageProcessor = const AvatarImageProcessor(),
    this._sessionEpoch,
    this._supportDirProvider,
  });

  final SupabaseClient _client;
  final AvatarImageProcessor _imageProcessor;
  final SessionEpoch? _sessionEpoch;
  final Future<Directory> Function()? _supportDirProvider;

  String _requireUserId(String? override) {
    final id = override ?? _client.auth.currentUser?.id;
    if (id == null || id.isEmpty) {
      throw const AppFailure('Sign in again to continue.', code: 'unauth');
    }
    return id;
  }

  @override
  Future<CitizenProfile> getProfile({String? userId}) async {
    final id = _requireUserId(userId);
    final capturedEpoch = _sessionEpoch?.current;
    final row = await _client
        .from('profiles')
        .select('id,ic_number,full_name,enrolment_status,avatar_path')
        .eq('id', id)
        .single();

    final avatarPath = row['avatar_path'] as String?;
    String? signedUrl;
    Uint8List? cachedBytes;
    if (avatarPath != null && avatarPath.isNotEmpty) {
      try {
        signedUrl = await _client.storage
            .from('avatars')
            .createSignedUrl(avatarPath, 3600);
      } catch (_) {
        // Offline fallback uses local copy below.
      }
      cachedBytes = await _readLocalAvatar(id);
      if (cachedBytes == null) {
        try {
          final downloaded = await _client.storage
              .from('avatars')
              .download(avatarPath);
          if (downloaded.isNotEmpty) {
            cachedBytes = downloaded;
            await _saveLocalAvatar(
              id,
              downloaded,
              expectedEpoch: capturedEpoch,
            );
          }
        } catch (_) {
          // Offline or unavailable avatar download falls back to signedUrl / placeholder.
        }
      }
    }

    return CitizenProfile(
      userId: id,
      displayName: row['full_name'] as String? ?? 'Citizen',
      icNumberMasked: AuthValidators.maskIc(row['ic_number'] as String? ?? ''),
      enrolmentStatus: row['enrolment_status'] as String? ?? '',
      avatarPath: avatarPath,
      avatarUrl: signedUrl,
      avatarBytes: cachedBytes,
    );
  }

  @override
  Future<CitizenProfile> updateProfile({
    required String displayName,
    String? phoneNumber,
    String? userId,
  }) async {
    AuthValidators.validateFullName(displayName);
    final id = _requireUserId(userId);
    await _client
        .from('profiles')
        .update({'full_name': displayName.trim()})
        .eq('id', id);
    return getProfile(userId: id);
  }

  @override
  Future<CitizenProfile> uploadAvatarBytes({
    required Uint8List rawBytes,
    String? userId,
  }) async {
    final id = _requireUserId(userId);
    final capturedEpoch = _sessionEpoch?.current;
    final jpegBytes = _imageProcessor.processToAvatarJpeg(rawBytes);
    final objectPath = '$id/avatar.jpg';

    await _client.storage
        .from('avatars')
        .uploadBinary(
          objectPath,
          jpegBytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );

    await _client
        .from('profiles')
        .update({'avatar_path': objectPath})
        .eq('id', id);

    await _saveLocalAvatar(id, jpegBytes, expectedEpoch: capturedEpoch);
    String? signedUrl;
    try {
      signedUrl = await _client.storage
          .from('avatars')
          .createSignedUrl(objectPath, 3600);
    } catch (_) {
      // Signed URL failure still leaves local copy intact.
    }

    final current = await getProfile(userId: id);
    return current.copyWith(
      avatarPath: objectPath,
      avatarUrl: signedUrl,
      avatarBytes: jpegBytes,
    );
  }

  @override
  Future<void> changePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirm,
  }) async {
    AuthValidators.validateChangePin(
      currentPin: currentPin,
      newPin: newPin,
      newPinConfirm: newPinConfirm,
    );
    try {
      await _client.rpc<void>(
        'sfg_change_pin',
        params: {
          'p_current_pin': currentPin,
          'p_new_pin': newPin,
          'p_new_pin_confirm': newPinConfirm,
        },
      );
    } on PostgrestException catch (error) {
      throw _mapChangePinError(error);
    }
  }

  AppFailure _mapChangePinError(PostgrestException error) {
    final text = '${error.message} ${error.details ?? ''}'.toLowerCase();
    if (text.contains('wrong_pin')) {
      return const AppFailure('Current PIN is incorrect.', code: 'wrong_pin');
    }
    if (text.contains('pin_blocklisted')) {
      return const AppFailure(
        'Choose a less predictable six-digit PIN.',
        code: 'pin_blocklisted',
      );
    }
    if (text.contains('pin_unchanged')) {
      return const AppFailure(
        'Your new PIN must be different from the current PIN.',
        code: 'pin_unchanged',
      );
    }
    if (text.contains('pin_mismatch')) {
      return const AppFailure(
        'The PIN confirmation does not match.',
        code: 'pin_mismatch',
      );
    }
    return AppFailure(
      error.message.isNotEmpty ? error.message : 'Unable to change the PIN.',
    );
  }

  Future<File> _localAvatarFile(String userId) async {
    final dir = await (_supportDirProvider ?? getApplicationSupportDirectory)();
    return File(p.join(dir.path, 'avatars', '${userId}_avatar.jpg'));
  }

  bool _isAvatarWriteValid(String userId, int? expectedEpoch) {
    if (_client.auth.currentUser?.id != userId) {
      return false;
    }
    final epoch = _sessionEpoch;
    return expectedEpoch == null ||
        epoch == null ||
        epoch.current == expectedEpoch;
  }

  Future<void> _saveLocalAvatar(
    String userId,
    Uint8List bytes, {
    int? expectedEpoch,
  }) async {
    if (!_isAvatarWriteValid(userId, expectedEpoch)) {
      return;
    }
    try {
      final file = await _localAvatarFile(userId);
      if (!_isAvatarWriteValid(userId, expectedEpoch)) {
        return;
      }
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      if (!_isAvatarWriteValid(userId, expectedEpoch) && await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Local cache write is best-effort.
    }
  }

  Future<Uint8List?> _readLocalAvatar(String userId) async {
    try {
      final file = await _localAvatarFile(userId);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } catch (_) {
      // Missing local avatar is non-fatal.
    }
    return null;
  }

  @override
  Future<void> clearLocalDataForUser(String userId) async {
    try {
      final file = await _localAvatarFile(userId);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup only.
    }
  }
}
