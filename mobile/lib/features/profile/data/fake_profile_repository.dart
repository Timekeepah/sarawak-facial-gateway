import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

/// In-memory synthetic implementation of [ProfileRepository].
class FakeProfileRepository implements ProfileRepository {
  CitizenProfile _profile = const CitizenProfile(
    displayName: 'Demo Citizen',
    icNumberMasked: '000000-00-0000',
    enrolmentStatus: 'DEMO_MODE',
    phoneNumber: '+60 12-000 0000',
  );

  @override
  Future<CitizenProfile> getProfile() async => _profile;

  @override
  Future<CitizenProfile> updateProfile({
    required String displayName,
    String? phoneNumber,
  }) async {
    _profile = _profile.copyWith(
      displayName: displayName.trim(),
      phoneNumber: phoneNumber?.trim(),
    );
    return _profile;
  }

  @override
  Future<String> uploadAvatar({required String localPath}) async {
    final uri = 'local-demo://$localPath';
    _profile = _profile.copyWith(avatarUrl: uri);
    return uri;
  }
}
