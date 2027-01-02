import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';

void main() {
  test(
    'Finding 1: a reply missing the turn cannot credit a different pose',
    () async {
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
      final replies = [
        ['front'],
        ['front', 'left'],
        ['front', 'right'],
      ];
      final requested = <String>[];
      final afterMissingPose = <String>[];
      for (int i = 0; i < 3; i++) {
        requested.add(bloc.state.currentPose.id);
        repo.nextCaptureResult = BiometricCaptureResult(
          captureStatus: 'CAPTURE_READY',
          livenessStatus: 'PAD_LIVE',
          positionsComplete: replies[i],
          templatesAccepted: replies[i].length,
          requiredPositions: ['front', 'right', 'left'],
        );
        bloc.add(FaceScanFrameCaptured(rawImageBytes: frame));
        await pumpEventQueue();
        if (i == 1) {
          afterMissingPose.addAll(bloc.state.acceptedPoses);
        }
      }
      expect(repo.submittedFrameCount, 3);
      final state = bloc.state;
      expect(requested, ['front', 'right', 'right']);
      expect(
        [
          afterMissingPose,
          state.acceptedPoses,
          state.currentPose.id,
          state.allPosesCaptured,
          state.stage.name,
        ],
        [
          ['front'],
          ['front', 'right'],
          'left',
          false,
          'capturing',
        ],
      );
    },
  );
}
