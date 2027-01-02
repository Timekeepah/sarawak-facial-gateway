import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/features/auth/presentation/widgets/hero_doorway_widget.dart';
import 'package:sfg_mobile/features/auth/presentation/widgets/sfg_pin_dots.dart';
import 'package:sfg_mobile/features/dashboard/presentation/widgets/animated_activity_tile.dart';
import 'package:sfg_mobile/features/dashboard/presentation/widgets/rolling_balance_text.dart';
import 'package:sfg_mobile/features/face_scan/presentation/widgets/face_scan_camera_frame.dart';
import 'package:sfg_mobile/features/receipts/presentation/widgets/receipt_print_reveal.dart';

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
  for (final name in [
    'door',
    'balance',
    'activity',
    'PIN',
    'receipt',
    'face',
  ]) {
    testWidgets('Finding 4: switch animations off during $name', (t) async {
      HeroDoorwayWidget.resetIntroForTest();
      Widget screen(bool off, bool changed) {
        final w = switch (name) {
          'door' => const HeroDoorwayWidget(),
          'balance' => RollingBalanceText(
            amount: changed ? 100 : 20,
            currency: 'MYR',
            hidden: false,
            style: const TextStyle(fontSize: 24),
          ),
          'activity' => const AnimatedActivityTile(
            animateIn: true,
            child: SizedBox(height: 90),
          ),
          'PIN' => SfgPinDots(length: changed ? 6 : 0, shakeToken: 0),
          'receipt' => const ReceiptPrintReveal(child: SizedBox(height: 160)),
          _ => frame(true),
        };
        return MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: off),
            child: Scaffold(body: w),
          ),
        );
      }

      await t.pumpWidget(screen(false, false));
      await t.pumpWidget(screen(false, true));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await t.pumpWidget(screen(true, true));
      await t.pump();
      final finished = switch (name) {
        'door' =>
          (t.widget<CustomPaint>(k('welcome_hero_doorway')).painter
                      as HeroDoorwayPainter)
                  .dotProgresses
                  .last ==
              1,
        'balance' => k('dashboard_balance_text').evaluate().isNotEmpty,
        'activity' =>
          find.byType(SizeTransition).evaluate().isEmpty ||
              t
                      .widget<SizeTransition>(find.byType(SizeTransition))
                      .sizeFactor
                      .value ==
                  1,
        'PIN' =>
          t.widget<Transform>(k('pin_dot_transform_0')).transform.storage[13] ==
              0,
        'receipt' =>
          t.widget<Align>(k('receipt_print_align')).heightFactor == 1,
        _ => !line(t).isSweeping,
      };
      expect([finished, t.binding.transientCallbackCount], [true, 0]);
    });
  }
}
