import 'dart:typed_data';

import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:sfg_mobile/features/profile/data/avatar_image_processor.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

/// In-memory synthetic [ProfileRepository] keyed by `userId` so edits and
/// avatar uploads persist across sign-out / sign-in inside the same process.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({
    this._imageProcessor = const AvatarImageProcessor(),
    this._currentUserProvider,
  });

  final AvatarImageProcessor _imageProcessor;
  final AuthUser? Function()? _currentUserProvider;
  final Map<String, CitizenProfile> _profilesByUser = {};
  final Map<String, Uint8List> storageObjects = {};

  CitizenProfile _ensureProfile(String userId) {
    final signedIn = _currentUserProvider?.call();
    final matchedUser = signedIn != null && signedIn.id == userId
        ? signedIn
        : null;
    final maskedIc =
        matchedUser != null && matchedUser.icNumberMasked.isNotEmpty
        ? matchedUser.icNumberMasked
        : '••••••-••-5555';
    return _profilesByUser.putIfAbsent(
      userId,
      () => CitizenProfile(
        userId: userId,
        displayName: matchedUser?.displayName ?? 'Demo Citizen',
        icNumberMasked: maskedIc,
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
    AuthValidators.validateChangePin(
      currentPin: currentPin,
      newPin: newPin,
      newPinConfirm: newPinConfirm,
    );
  }

  @override
  Future<void> clearLocalDataForUser(String userId) async {}
}
