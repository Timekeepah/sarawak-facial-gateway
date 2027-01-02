import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';

void main() {
  test('Finding 1: front alone cannot confirm either turn', () async {
    final repo = FakeFaceEnrolmentRepository();
    final bloc = FaceScanBloc(repository: repo);
    addTearDown(bloc.close);
    bloc.add(const FaceScanConsentToggled(accepted: true));
    await pumpEventQueue();
    bloc.add(const FaceScanStarted());
    await pumpEventQueue();
    final frame = Uint8List.fromList(
      img.encodeJpg(img.Image(width: 100, height: 100)),
    );
    // An otherwise successful reply omits the requested turn twice.
    for (int i = 0; i < 3; i++) {
      repo.nextCaptureResult = const BiometricCaptureResult(
        captureStatus: 'CAPTURE_READY',
        livenessStatus: 'PAD_LIVE',
        positionsComplete: ['front'],
        templatesAccepted: 1,
        requiredPositions: ['front', 'right', 'left'],
      );
      bloc.add(FaceScanFrameCaptured(rawImageBytes: frame));
      await pumpEventQueue();
    }
    expect(repo.submittedFrameCount, 3);
    final state = bloc.state;
    expect(
      [state.acceptedPoses, state.currentPose.id, state.allPosesCaptured],
      [
        ['front'],
        'right',
        false,
      ],
    );
  });
}
