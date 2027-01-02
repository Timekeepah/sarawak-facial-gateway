import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/features/face_scan/presentation/widgets/face_scan_camera_frame.dart';

Finder k(String name) => find.byKey(Key(name));
FaceCheckingLinePainter line(WidgetTester t) =>
    t.widget<CustomPaint>(k('face_scan_checking_line')).painter
        as FaceCheckingLinePainter;
Widget frame(bool checking) => FaceScanCameraFrame(
  acceptedPoses: const [],
  isChecking: checking,
  allAccepted: false,
  hasError: false,
  cameraContent: const SizedBox(),
);
void main() {
  testWidgets('Finding 6: hidden sweep ticker should not outlive the result', (
    t,
  ) async {
    await t.pumpWidget(MaterialApp(home: frame(true)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    await t.pumpWidget(MaterialApp(home: frame(false)));
    await t.pump();
    expect(line(t).isSweeping, false);

    // Allow one more frame for the state change, without waiting for a duration.
    await t.pump();
    expect(
      t.binding.transientCallbackCount,
      0,
      reason: 'The scan is idle. No sweep should still be scheduling frames.',
    );
  });
}
