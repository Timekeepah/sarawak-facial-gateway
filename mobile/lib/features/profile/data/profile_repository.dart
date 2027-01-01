import 'package:equatable/equatable.dart';

class CitizenProfile extends Equatable {
  const CitizenProfile({
    required this.displayName,
    required this.icNumberMasked,
    required this.enrolmentStatus,
    this.phoneNumber,
    this.avatarUrl,
  });

  final String displayName;
  final String icNumberMasked;
  final String enrolmentStatus;
  final String? phoneNumber;
  final String? avatarUrl;

  CitizenProfile copyWith({
    String? displayName,
    String? phoneNumber,
    String? avatarUrl,
  }) {
    return CitizenProfile(
      displayName: displayName ?? this.displayName,
      icNumberMasked: icNumberMasked,
      enrolmentStatus: enrolmentStatus,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  List<Object?> get props => [
    displayName,
    icNumberMasked,
    enrolmentStatus,
    phoneNumber,
    avatarUrl,
  ];
}

/// Data-source contract for citizen profile details and avatar upload.
abstract interface class ProfileRepository {
  Future<CitizenProfile> getProfile();

  Future<CitizenProfile> updateProfile({
    required String displayName,
    String? phoneNumber,
  });

  Future<String> uploadAvatar({required String localPath});
}
