import 'dart:typed_data';

import 'package:equatable/equatable.dart';

class CitizenProfile extends Equatable {
  const CitizenProfile({
    required this.displayName,
    required this.icNumberMasked,
    required this.enrolmentStatus,
    this.userId = 'demo-citizen-001',
    this.phoneNumber,
    this.avatarPath,
    this.avatarUrl,
    this.avatarBytes,
  });

  final String userId;
  final String displayName;
  final String icNumberMasked;
  final String enrolmentStatus;
  final String? phoneNumber;
  final String? avatarPath;
  final String? avatarUrl;
  final Uint8List? avatarBytes;

  CitizenProfile copyWith({
    String? displayName,
    String? phoneNumber,
    String? avatarPath,
    String? avatarUrl,
    Uint8List? avatarBytes,
  }) {
    return CitizenProfile(
      userId: userId,
      displayName: displayName ?? this.displayName,
      icNumberMasked: icNumberMasked,
      enrolmentStatus: enrolmentStatus,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarPath: avatarPath ?? this.avatarPath,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarBytes: avatarBytes ?? this.avatarBytes,
    );
  }

  @override
  List<Object?> get props => [
    userId,
    displayName,
    icNumberMasked,
    enrolmentStatus,
    phoneNumber,
    avatarPath,
    avatarUrl,
    avatarBytes?.length,
  ];
}

/// Data-source contract for citizen profile details, avatar upload, and PIN change.
abstract interface class ProfileRepository {
  Future<CitizenProfile> getProfile({String? userId});

  Future<CitizenProfile> updateProfile({
    required String displayName,
    String? phoneNumber,
    String? userId,
  });

  Future<CitizenProfile> uploadAvatarBytes({
    required Uint8List rawBytes,
    String? userId,
  });

  Future<void> changePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirm,
  });

  Future<void> clearLocalDataForUser(String userId);
}
