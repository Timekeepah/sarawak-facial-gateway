import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

class ProfileState extends Equatable {
  const ProfileState({
    this.isLoading = false,
    this.profile,
    this.message,
    this.errorMessage,
    this.cameraDenied = false,
  });

  final bool isLoading;
  final CitizenProfile? profile;
  final String? message;
  final String? errorMessage;
  final bool cameraDenied;

  @override
  List<Object?> get props => [
    isLoading,
    profile,
    message,
    errorMessage,
    cameraDenied,
  ];
}

class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({
    required this._profileRepository,
    MediaPickerService? mediaPickerService,
  }) : _mediaPickerService = mediaPickerService ?? FakeMediaPickerService(),
       super(const ProfileState());

  final ProfileRepository _profileRepository;
  final MediaPickerService _mediaPickerService;
  int _generation = 0;

  Future<void> loadProfile({String? userId}) async {
    final gen = ++_generation;
    emit(const ProfileState(isLoading: true));
    try {
      final profile = await _profileRepository.getProfile(userId: userId);
      if (isClosed || gen != _generation) {
        return;
      }
      emit(ProfileState(profile: profile));
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(const ProfileState(errorMessage: 'Unable to load profile.'));
    }
  }

  Future<void> updateDisplayName(String displayName, {String? userId}) async {
    final gen = _generation;
    try {
      final updated = await _profileRepository.updateProfile(
        displayName: displayName,
        userId: userId,
      );
      if (isClosed || gen != _generation) {
        return;
      }
      emit(ProfileState(profile: updated, message: 'Name updated.'));
    } on AppFailure catch (failure) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(ProfileState(profile: state.profile, errorMessage: failure.message));
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        ProfileState(
          profile: state.profile,
          errorMessage: 'Unable to update your name.',
        ),
      );
    }
  }

  Future<void> pickAndUploadAvatar(
    AvatarMediaSource source, {
    String? userId,
  }) async {
    final gen = _generation;
    final ownerUserId = userId ?? state.profile?.userId;
    try {
      final bytes = await _mediaPickerService.pickImageBytes(source);
      if (bytes == null || isClosed || gen != _generation) {
        return;
      }
      final updated = await _profileRepository.uploadAvatarBytes(
        rawBytes: bytes,
        userId: ownerUserId,
      );
      if (isClosed || gen != _generation) {
        return;
      }
      emit(ProfileState(profile: updated, message: 'Profile picture saved.'));
    } on AppFailure catch (failure) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        ProfileState(
          profile: state.profile,
          errorMessage: failure.message,
          cameraDenied: failure.code == 'camera_permission_denied',
        ),
      );
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        ProfileState(
          profile: state.profile,
          errorMessage: 'Could not upload profile picture.',
        ),
      );
    }
  }

  Future<void> openMediaSettings() => _mediaPickerService.openSettings();

  void clear() {
    _generation++;
    emit(const ProfileState());
  }
}
