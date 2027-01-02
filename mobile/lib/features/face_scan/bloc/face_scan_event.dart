import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

sealed class FaceScanEvent extends Equatable {
  const FaceScanEvent();

  @override
  List<Object?> get props => [];
}

final class FaceScanConsentToggled extends FaceScanEvent {
  const FaceScanConsentToggled({required this.accepted});

  final bool accepted;

  @override
  List<Object?> get props => [accepted];
}

final class FaceScanStarted extends FaceScanEvent {
  const FaceScanStarted({this.purpose = BiometricPurpose.enrol});

  final BiometricPurpose purpose;

  @override
  List<Object?> get props => [purpose];
}

final class FaceScanFrameCaptured extends FaceScanEvent {
  const FaceScanFrameCaptured({required this.rawImageBytes});

  final Uint8List rawImageBytes;

  @override
  List<Object?> get props => [rawImageBytes.length];
}

final class FaceScanCompleted extends FaceScanEvent {
  const FaceScanCompleted();
}

final class FaceScanCancelled extends FaceScanEvent {
  const FaceScanCancelled();
}

final class FaceScanRestartRequested extends FaceScanEvent {
  const FaceScanRestartRequested();
}
