import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';
import 'package:sfg_mobile/features/face_scan/presentation/widgets/face_scan_camera_frame.dart';

class Scan extends FakeFaceEnrolmentRepository {
  final saved = Completer<BiometricCompleteResult>();
  @override
  Future<BiometricCompleteResult> completeSession(BiometricSession s) =>
      saved.future;
}

Finder key(String k) => find.byKey(Key(k));
Future<void> tap(WidgetTester t, String k) async {
  await t.ensureVisible(key(k));
  await t.tap(key(k));
  await t.pump();
  await t.pump();
}

Future<FakeCameraCaptureController> camera(
  WidgetTester t,
  Scan repo, {
  bool denied = false,
  bool off = false,
  VoidCallback? done,
}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeCameraCaptureController(
    sampleImageBytes: Uint8List.fromList(
      img.encodeJpg(img.Image(width: 100, height: 100)),
    ),
    initialStatus: denied
        ? CameraInitStatus.permissionDenied
        : CameraInitStatus.ready,
  );
  await t.pumpWidget(
    RepositoryProvider<FaceEnrolmentRepository>.value(
      value: repo,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (ctx, w) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(disableAnimations: off),
          child: w!,
        ),
        home: FaceScanScreen(
          purpose: BiometricPurpose.enrol,
          onCompleted: done ?? () {},
          cameraControllerFactory: () => c,
        ),
      ),
    ),
  );
  await tap(t, 'face_scan_consent_checkbox');
  await t.pumpAndSettle();
  await tap(t, 'face_scan_consent_continue');
  await t.pumpAndSettle();
  return c;
}

double tick(WidgetTester t) => key('face_scan_complete_tick').evaluate().isEmpty
    ? 0
    : (t.widget<CustomPaint>(key('face_scan_complete_tick')).painter
              as FaceCompleteTickPainter)
          .tickProgress;
void main() {
  for (final off in [true, false]) {
    testWidgets(
      'Finding 2: failed final save should not show a large green tick off=$off',
      (t) async {
        final repo = Scan();
        var done = 0;
        await camera(t, repo, off: off, done: () => done++);
        for (var i = 1; i <= 3; i++) {
          await tap(t, 'face_scan_capture_button');
          await t.pumpAndSettle();
          expect(repo.submittedFrameCount, i);
          if (i < 3) expect(tick(t), 0);
        }
        await t.pumpAndSettle();
        expect(done, 0);
        await tap(t, 'face_scan_complete_button');
        await t.pump(const Duration(seconds: 2));
        expect(find.text('Face enrolment complete.'), findsNothing);
        expect(done, 0);
        repo.saved.completeError(TimeoutException('offline'));
        await t.pumpAndSettle();
        expect(done, 0);
        expect(key('face_scan_feedback_banner'), findsOneWidget);
        expect(
          tick(t),
          0,
          reason: 'A failed save should suppress the success mark',
        );
      },
    );
    testWidgets(
      'Finding 5: camera denied Settings needs a 48 dp hit target off=$off',
      (t) async {
        final c = await camera(t, Scan(), denied: true, off: off);
        final settings = find.text('Settings');
        await t.ensureVisible(settings);
        await t.pump();
        final box = t.renderObject<RenderBox>(
          find.widgetWithText(FilledButton, 'Settings'),
        );
        final height =
            (box.localToGlobal(Offset(0, box.size.height)) -
                    box.localToGlobal(Offset.zero))
                .dy;
        await t.tap(settings);
        await t.pump();
        expect(c.openedSettings, true);
        c.openedSettings = false;
        await t.tapAt(t.getCenter(settings) + const Offset(0, 23));
        await t.pump();
        expect(
          c.openedSettings,
          isTrue,
          reason:
              'A tap 23 dp below center missed Settings (button height $height dp).',
        );
      },
    );
  }
}
