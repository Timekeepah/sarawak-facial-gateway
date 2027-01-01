import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

enum FaceScanStage {
  consent,
  starting,
  capturing,
  uploading,
  readyToComplete,
  completing,
  completed,
  error,
}

class FaceScanState extends Equatable {
  const FaceScanState({
    this.stage = FaceScanStage.consent,
    this.purpose = BiometricPurpose.enrol,
    this.consentAccepted = false,
    this.session,
    this.acceptedPoses = const [],
    this.feedbackMessage,
    this.requiresNewSession = false,
    this.requiresSignIn = false,
    this.nextStep,
  });

  final FaceScanStage stage;
  final BiometricPurpose purpose;
  final bool consentAccepted;
  final BiometricSession? session;
  final List<String> acceptedPoses;
  final String? feedbackMessage;
  final bool requiresNewSession;
  final bool requiresSignIn;
  final String? nextStep;

  FacePose get currentPose {
    for (final pose in FacePose.requiredOrder) {
      if (!acceptedPoses.contains(pose.id)) {
        return pose;
      }
    }
    return FacePose.front;
  }

  bool get allPosesCaptured => acceptedPoses.length >= 3;

  FaceScanState copyWith({
    FaceScanStage? stage,
    BiometricPurpose? purpose,
    bool? consentAccepted,
    BiometricSession? session,
    bool clearSession = false,
    List<String>? acceptedPoses,
    String? feedbackMessage,
    bool clearFeedback = false,
    bool? requiresNewSession,
    bool? requiresSignIn,
    String? nextStep,
  }) {
    return FaceScanState(
      stage: stage ?? this.stage,
      purpose: purpose ?? this.purpose,
      consentAccepted: consentAccepted ?? this.consentAccepted,
      session: clearSession ? null : (session ?? this.session),
      acceptedPoses: acceptedPoses ?? this.acceptedPoses,
      feedbackMessage: clearFeedback
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
      requiresNewSession: requiresNewSession ?? this.requiresNewSession,
      requiresSignIn: requiresSignIn ?? this.requiresSignIn,
      nextStep: nextStep ?? this.nextStep,
    );
  }

  @override
  List<Object?> get props => [
    stage,
    purpose,
    consentAccepted,
    session,
    acceptedPoses,
    feedbackMessage,
    requiresNewSession,
    requiresSignIn,
    nextStep,
  ];
}
