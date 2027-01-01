import 'package:equatable/equatable.dart';

enum BiometricPurpose {
  enrol('enrol'),
  reenrol('reenrol');

  const BiometricPurpose(this.apiValue);
  final String apiValue;
}

enum FacePose {
  front(
    id: 'front',
    label: 'Look straight',
    shortLabel: 'Front',
    instruction: 'Face the camera directly with both eyes visible.',
  ),
  right(
    id: 'right',
    label: 'Turn slightly right',
    shortLabel: 'Right',
    instruction: 'Turn your head slightly to your right and hold still.',
  ),
  left(
    id: 'left',
    label: 'Turn slightly left',
    shortLabel: 'Left',
    instruction: 'Turn your head slightly to your left and hold still.',
  );

  const FacePose({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.instruction,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String instruction;

  static const List<FacePose> requiredOrder = [front, right, left];

  static FacePose? fromId(String id) {
    for (final pose in values) {
      if (pose.id == id) {
        return pose;
      }
    }
    return null;
  }
}

class BiometricSession extends Equatable {
  const BiometricSession({
    required this.sessionId,
    required this.nonce,
    required this.purpose,
    required this.requiredPositions,
    required this.positionsComplete,
    this.expiresAt,
  });

  factory BiometricSession.fromJson(
    Map<String, Object?> json, {
    BiometricPurpose defaultPurpose = BiometricPurpose.enrol,
  }) {
    final purposeRaw = json['purpose'] as String?;
    final purpose = purposeRaw == 'reenrol'
        ? BiometricPurpose.reenrol
        : defaultPurpose;
    return BiometricSession(
      sessionId: json['session_id'] as String? ?? '',
      nonce: json['nonce'] as String? ?? '',
      purpose: purpose,
      requiredPositions: _stringList(
        json['required_positions'],
        fallback: const ['front', 'right', 'left'],
      ),
      positionsComplete: _stringList(json['positions_complete']),
      expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
    );
  }

  final String sessionId;
  final String nonce;
  final BiometricPurpose purpose;
  final List<String> requiredPositions;
  final List<String> positionsComplete;
  final DateTime? expiresAt;

  @override
  List<Object?> get props => [
    sessionId,
    nonce,
    purpose,
    requiredPositions,
    positionsComplete,
    expiresAt,
  ];
}

class BiometricCaptureResult extends Equatable {
  const BiometricCaptureResult({
    required this.captureStatus,
    this.livenessStatus,
    this.diagnosticCode,
    this.serverMessage,
    required this.positionsComplete,
    required this.templatesAccepted,
    required this.requiredPositions,
  });

  factory BiometricCaptureResult.fromJson(Map<String, Object?> json) {
    return BiometricCaptureResult(
      captureStatus: json['capture_status'] as String? ?? '',
      livenessStatus: json['liveness_status'] as String?,
      diagnosticCode: (json['diagnostic_code'] ?? json['error']) as String?,
      serverMessage: json['message'] as String?,
      positionsComplete: _stringList(json['positions_complete']),
      templatesAccepted: (json['templates_accepted'] as num?)?.toInt() ?? 0,
      requiredPositions: _stringList(
        json['required_positions'],
        fallback: const ['front', 'right', 'left'],
      ),
    );
  }

  final String captureStatus;
  final String? livenessStatus;
  final String? diagnosticCode;
  final String? serverMessage;
  final List<String> positionsComplete;
  final int templatesAccepted;
  final List<String> requiredPositions;

  bool get isAccepted =>
      captureStatus == 'CAPTURE_READY' && livenessStatus == 'PAD_LIVE';

  @override
  List<Object?> get props => [
    captureStatus,
    livenessStatus,
    diagnosticCode,
    serverMessage,
    positionsComplete,
    templatesAccepted,
    requiredPositions,
  ];
}

class BiometricCompleteResult extends Equatable {
  const BiometricCompleteResult({
    required this.enrolmentStatus,
    required this.templateStatus,
    required this.templatesStored,
    required this.nextStep,
  });

  factory BiometricCompleteResult.fromJson(Map<String, Object?> json) {
    return BiometricCompleteResult(
      enrolmentStatus: json['enrolment_status'] as String? ?? '',
      templateStatus: json['template_status'] as String? ?? '',
      templatesStored: (json['templates_stored'] as num?)?.toInt() ?? 0,
      nextStep: json['next_step'] as String? ?? '',
    );
  }

  final String enrolmentStatus;
  final String templateStatus;
  final int templatesStored;
  final String nextStep;

  @override
  List<Object?> get props => [
    enrolmentStatus,
    templateStatus,
    templatesStored,
    nextStep,
  ];
}

class BiometricStatusResult extends Equatable {
  const BiometricStatusResult({
    required this.templatesStored,
    required this.enrolmentStatus,
    required this.positionsComplete,
    required this.requiredPositions,
    this.templateStatus,
  });

  factory BiometricStatusResult.fromJson(Map<String, Object?> json) {
    return BiometricStatusResult(
      templatesStored: (json['templates_stored'] as num?)?.toInt() ?? 0,
      templateStatus: json['template_status'] as String?,
      enrolmentStatus: json['enrolment_status'] as String? ?? '',
      positionsComplete: _stringList(json['positions_complete']),
      requiredPositions: _stringList(
        json['required_positions'],
        fallback: const ['front', 'right', 'left'],
      ),
    );
  }

  final int templatesStored;
  final String? templateStatus;
  final String enrolmentStatus;
  final List<String> positionsComplete;
  final List<String> requiredPositions;

  @override
  List<Object?> get props => [
    templatesStored,
    templateStatus,
    enrolmentStatus,
    positionsComplete,
    requiredPositions,
  ];
}

List<String> _stringList(Object? raw, {List<String> fallback = const []}) {
  if (raw is List) {
    return raw.whereType<String>().toList(growable: false);
  }
  return fallback;
}
