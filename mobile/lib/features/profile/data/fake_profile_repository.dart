import 'dart:typed_data';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:sfg_mobile/features/profile/data/avatar_image_processor.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

/// In-memory synthetic [ProfileRepository] keyed by `userId` so edits and
/// avatar uploads persist across sign-out / sign-in inside the same process.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this._imageProcessor = const AvatarImageProcessor()});

  final AvatarImageProcessor _imageProcessor;
  final Map<String, CitizenProfile> _profilesByUser = {};
  final Map<String, Uint8List> storageObjects = {};

  CitizenProfile _ensureProfile(String userId) {
    return _profilesByUser.putIfAbsent(
      userId,
      () => CitizenProfile(
        userId: userId,
        displayName: 'Demo Citizen',
        icNumberMasked: '000000-00-0000',
        enrolmentStatus: 'ENROLMENT_COMPLETED',
        phoneNumber: '+60 12-000 0000',
      ),
    );
  }

  @override
  Future<CitizenProfile> getProfile({String? userId}) async {
    return _ensureProfile(userId ?? 'demo-citizen-001');
  }

  @override
  Future<CitizenProfile> updateProfile({
    required String displayName,
    String? phoneNumber,
    String? userId,
  }) async {
    AuthValidators.validateFullName(displayName);
    final id = userId ?? 'demo-citizen-001';
    final updated = _ensureProfile(id).copyWith(
      displayName: displayName.trim(),
      phoneNumber: phoneNumber?.trim(),
    );
    _profilesByUser[id] = updated;
    return updated;
  }

  @override
  Future<CitizenProfile> uploadAvatarBytes({
    required Uint8List rawBytes,
    String? userId,
  }) async {
    final id = userId ?? 'demo-citizen-001';
    final processed = _imageProcessor.processToAvatarJpeg(rawBytes);
    final objectPath = '$id/avatar.jpg';
    storageObjects['avatars/$objectPath'] = processed;

    final updated = _ensureProfile(id).copyWith(
      avatarPath: objectPath,
      avatarUrl: 'signed://avatars/$objectPath',
      avatarBytes: processed,
    );
    _profilesByUser[id] = updated;
    return updated;
  }

  @override
  Future<void> changePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirm,
  }) async {
    if (!RegExp(r'^\d{6}$').hasMatch(currentPin)) {
      throw const AppFailure('Current PIN is invalid.', code: 'wrong_pin');
    }
    AuthValidators.validatePin(pin: newPin, pinConfirm: newPinConfirm);
    if (currentPin == newPin) {
      throw const AppFailure(
        'Your new PIN must be different from the current PIN.',
        code: 'pin_unchanged',
      );
    }
  }
}
