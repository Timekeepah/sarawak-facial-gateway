import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

class ProfileState extends Equatable {
  const ProfileState({
    this.isLoading = false,
    this.profile,
    this.message,
    this.errorMessage,
  });

  final bool isLoading;
  final CitizenProfile? profile;
  final String? message;
  final String? errorMessage;

  @override
  List<Object?> get props => [isLoading, profile, message, errorMessage];
}

class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({required this._profileRepository})
    : super(const ProfileState());

  final ProfileRepository _profileRepository;

  Future<void> loadProfile() async {
    emit(const ProfileState(isLoading: true));
    try {
      final profile = await _profileRepository.getProfile();
      emit(ProfileState(profile: profile));
    } catch (_) {
      emit(const ProfileState(errorMessage: 'Unable to load profile.'));
    }
  }

  Future<void> updateProfile({
    required String displayName,
    String? phoneNumber,
  }) async {
    try {
      final updated = await _profileRepository.updateProfile(
        displayName: displayName,
        phoneNumber: phoneNumber,
      );
      emit(ProfileState(profile: updated, message: 'Demo profile updated.'));
    } catch (_) {
      emit(
        ProfileState(
          profile: state.profile,
          errorMessage: 'Unable to update profile.',
        ),
      );
    }
  }

  Future<void> simulateAvatarSelection() async {
    try {
      await _profileRepository.uploadAvatar(localPath: 'demo_avatar.png');
      final updated = await _profileRepository.getProfile();
      emit(
        ProfileState(
          profile: updated,
          message:
              'Camera/gallery upload plugs in during the profile milestone.',
        ),
      );
    } catch (_) {
      emit(
        ProfileState(
          profile: state.profile,
          errorMessage: 'Unable to simulate avatar upload.',
        ),
      );
    }
  }
}
