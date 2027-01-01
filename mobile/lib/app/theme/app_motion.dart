import 'package:material_ui/material_ui.dart';

/// Centralized motion durations, curves, and step counts for SFG Mobile.
///
/// Screens and motion widgets must read durations and curves from here rather
/// than embedding raw literals, and should pass durations through [resolve] so
/// animations collapse to [Duration.zero] when reduced motion is enabled.
abstract final class AppMotion {
  /// Whether the platform or user asked to disable animations.
  static bool reduceMotionOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// Returns [Duration.zero] when [reduceMotionOf] is true, else [duration].
  static Duration resolve(BuildContext context, Duration duration) =>
      reduceMotionOf(context) ? Duration.zero : duration;

  // 1. Welcome door + register walk-through
  static const Duration doorSwingDuration = Duration(milliseconds: 850);
  static const Curve doorSwingCurve = Cubic(0.35, 0.6, 0.2, 1.0);
  static const Duration doorDotStagger = Duration(milliseconds: 60);
  static const Duration doorDotPopDuration = Duration(milliseconds: 220);
  static const Curve doorDotPopCurve = Curves.easeOutBack;
  static const Duration doorWalkForwardDuration = Duration(milliseconds: 720);
  static const Duration doorWalkReverseDuration = Duration(milliseconds: 420);
  static const Curve doorWalkCurve = Cubic(0.65, 0.0, 0.25, 1.0);

  // 2. Dashboard balance & new activity row
  static const Duration balanceRollDuration = Duration(milliseconds: 900);
  static const Duration balanceDigitStagger = Duration(milliseconds: 45);
  static const Curve balanceRollCurve = Curves.easeOutCubic;
  static const Duration activityRowGrowDuration = Duration(milliseconds: 600);
  static const Curve activityRowGrowCurve = Curves.easeOutCubic;

  // 3. PIN dots
  static const Duration pinDotPopDuration = Duration(milliseconds: 320);
  static const Curve pinDotPopCurve = Curves.easeOutBack;
  static const Duration pinWaveDuration = Duration(milliseconds: 500);
  static const Curve pinWaveCurve = Curves.easeInOut;
  static const Duration pinShakeDuration = Duration(milliseconds: 360);
  static const Curve pinShakeCurve = Curves.easeInOut;

  // 4. Receipt detail print reveal
  static const Duration receiptPrintDuration = Duration(milliseconds: 1050);
  static const int receiptPrintSteps = 14;
  static const Curve receiptPrintCurve = Curves.linear;

  // 5. Face scan arches, tick, and checking scan line
  static const Duration faceArchDrawDuration = Duration(milliseconds: 750);
  static const Curve faceArchDrawCurve = Curves.easeOutCubic;
  static const Duration faceTickDrawDuration = Duration(milliseconds: 450);
  static const Curve faceTickDrawCurve = Curves.easeOutCubic;
  static const Duration faceCheckingSweepDuration = Duration(
    milliseconds: 1400,
  );
  static const int faceCheckingMaxSweeps = 12;
}
