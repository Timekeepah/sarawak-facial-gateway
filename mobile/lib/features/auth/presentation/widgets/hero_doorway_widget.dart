import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Animated redraw of `hero-doorway.svg` for Welcome.
///
/// On the first Welcome of an app start, the two `#C2410C` door leaves swing
/// open on their outer edges to reveal the white opening and calm face, then
/// the six PIN dots pop in one by one. Subsequent mounts start open.
class HeroDoorwayWidget extends StatefulWidget {
  const HeroDoorwayWidget({super.key});

  static bool _hasPlayedIntro = false;

  /// Resets the one-shot intro flag so widget tests can verify the opening.
  @visibleForTesting
  static void resetIntroForTest() {
    _hasPlayedIntro = false;
  }

  @override
  State<HeroDoorwayWidget> createState() => _HeroDoorwayWidgetState();
}

class _HeroDoorwayWidgetState extends State<HeroDoorwayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final bool _shouldPlayIntro;
  bool _initialized = false;

  static final Duration _totalDuration =
      AppMotion.doorSwingDuration +
      AppMotion.doorDotStagger * 5 +
      AppMotion.doorDotPopDuration;

  @override
  void initState() {
    super.initState();
    _shouldPlayIntro = !HeroDoorwayWidget._hasPlayedIntro;
    HeroDoorwayWidget._hasPlayedIntro = true;
    _controller = AnimationController(
      vsync: this,
      duration: _totalDuration,
      value: _shouldPlayIntro ? 0.0 : 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotionOf(context)) {
      _initialized = true;
      _controller.stop();
      _controller.value = 1.0;
      return;
    }
    if (_initialized) {
      return;
    }
    _initialized = true;
    if (!_shouldPlayIntro) {
      return;
    }
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _doorOpenProgress(double t) {
    final totalMs = _totalDuration.inMilliseconds;
    final swingEnd = AppMotion.doorSwingDuration.inMilliseconds / totalMs;
    final raw = (t / swingEnd).clamp(0.0, 1.0);
    return AppMotion.doorSwingCurve.transform(raw);
  }

  List<double> _dotProgresses(double t) {
    final totalMs = _totalDuration.inMilliseconds;
    final swingMs = AppMotion.doorSwingDuration.inMilliseconds;
    final staggerMs = AppMotion.doorDotStagger.inMilliseconds;
    final popMs = AppMotion.doorDotPopDuration.inMilliseconds;
    return List<double>.generate(6, (index) {
      final start = (swingMs + index * staggerMs) / totalMs;
      final end = (swingMs + index * staggerMs + popMs) / totalMs;
      if (t <= start) {
        return 0.0;
      }
      if (t >= end) {
        return 1.0;
      }
      final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
      return AppMotion.doorDotPopCurve.transform(raw);
    }, growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Doorway with a face in the opening and six PIN dots',
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 260 / 300,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              return CustomPaint(
                key: const Key('welcome_hero_doorway'),
                painter: HeroDoorwayPainter(
                  openProgress: _doorOpenProgress(t),
                  dotProgresses: _dotProgresses(t),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Paints the receding doorway, calm face, two swinging leaves, step, and dots.
class HeroDoorwayPainter extends CustomPainter {
  const HeroDoorwayPainter({
    required this.openProgress,
    required this.dotProgresses,
  });

  final double openProgress;
  final List<double> dotProgresses;

  Path _buildArchPath(
    double cx,
    double top,
    double width,
    double bottom, {
    bool close = false,
  }) {
    final left = cx - width / 2;
    final right = cx + width / 2;
    final radius = width / 2;
    final path = Path()
      ..moveTo(left, bottom)
      ..lineTo(left, top + radius)
      ..arcToPoint(Offset(right, top + radius), radius: Radius.circular(radius))
      ..lineTo(right, bottom);
    if (close) {
      path.close();
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 260.0;
    final scaleY = size.height / 300.0;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    const cx = 130.0;
    const bottom = 256.0;

    // Outer receding arches matching hero-doorway.svg.
    const outerArches = <(double width, double top, double opacity)>[
      (222.0, 10.0, 0.28),
      (188.0, 26.0, 0.42),
      (154.0, 42.0, 0.60),
    ];
    for (final arch in outerArches) {
      final paint = Paint()
        ..color = AppColors.paper.withValues(alpha: arch.$3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawPath(_buildArchPath(cx, arch.$2, arch.$1, bottom), paint);
    }

    // White inner doorway opening.
    final openingPath = _buildArchPath(cx, 58.0, 122.0, bottom, close: true);
    canvas.drawPath(openingPath, Paint()..color = AppColors.paper);

    // Calm monoline face inside the white opening (no smile).
    final facePaint = Paint()
      ..color = AppColors.lintel
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.75;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(cx, 148), width: 57.0, height: 72.2),
      facePaint,
    );
    final eyePaint = Paint()..color = AppColors.lintel;
    canvas.drawCircle(const Offset(119.55, 142.3), 3.04, eyePaint);
    canvas.drawCircle(const Offset(140.45, 142.3), 3.04, eyePaint);

    // Orange corner brackets framing the face.
    final bracketPaint = Paint()
      ..color = AppColors.door
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final brackets = Path()
      ..moveTo(85, 110)
      ..lineTo(85, 94)
      ..lineTo(101, 94)
      ..moveTo(159, 94)
      ..lineTo(175, 94)
      ..lineTo(175, 110)
      ..moveTo(175, 186)
      ..lineTo(175, 202)
      ..lineTo(159, 202)
      ..moveTo(101, 202)
      ..lineTo(85, 202)
      ..lineTo(85, 186);
    canvas.drawPath(brackets, bracketPaint);

    // Two door leaves swinging outward on their outer edges.
    if (openProgress < 0.999) {
      canvas.save();
      canvas.clipPath(openingPath);
      final clamped = openProgress.clamp(0.0, 1.0);
      final angle = clamped * (math.pi / 2);
      _paintLeaf(
        canvas,
        isLeft: true,
        hingeX: 69.0,
        rect: const Rect.fromLTRB(69.0, 58.0, 130.0, bottom),
        angle: angle,
      );
      _paintLeaf(
        canvas,
        isLeft: false,
        hingeX: 191.0,
        rect: const Rect.fromLTRB(130.0, 58.0, 191.0, bottom),
        angle: angle,
      );
      canvas.restore();
    }

    // Door step.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(5, bottom, 250, 8),
        const Radius.circular(4),
      ),
      Paint()..color = AppColors.lintelDark,
    );

    // Six white PIN dots popping in one by one.
    const dotXs = <double>[92.5, 107.5, 122.5, 137.5, 152.5, 167.5];
    final dotPaint = Paint()..color = AppColors.paper;
    for (var i = 0; i < dotXs.length; i++) {
      final p = i < dotProgresses.length ? dotProgresses[i] : 1.0;
      if (p <= 0.01) {
        continue;
      }
      final radius = (4.5 * p).clamp(0.0, 6.2);
      canvas.drawCircle(Offset(dotXs[i], 286), radius, dotPaint);
    }

    canvas.restore();
  }

  void _paintLeaf(
    Canvas canvas, {
    required bool isLeft,
    required double hingeX,
    required Rect rect,
    required double angle,
  }) {
    canvas.save();
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0022)
      ..rotateY(isLeft ? angle : -angle);
    canvas.translate(hingeX, 157.0);
    canvas.transform(matrix.storage);
    canvas.translate(-hingeX, -157.0);

    canvas.drawRect(rect, Paint()..color = AppColors.lintel);

    // Subtle inner panel line (#9A3412).
    final panelRect = Rect.fromLTRB(
      rect.left + 8,
      rect.top + 48,
      rect.right - 8,
      rect.bottom - 14,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(panelRect, const Radius.circular(3)),
      Paint()
        ..color = AppColors.lintelDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Small peach knob near inner edge (#FED7AA).
    final knobX = isLeft ? rect.right - 10 : rect.left + 10;
    canvas.drawCircle(
      Offset(knobX, 170),
      3.2,
      Paint()..color = AppColors.peach,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HeroDoorwayPainter oldDelegate) {
    if (oldDelegate.openProgress != openProgress) {
      return true;
    }
    if (oldDelegate.dotProgresses.length != dotProgresses.length) {
      return true;
    }
    for (var i = 0; i < dotProgresses.length; i++) {
      if (oldDelegate.dotProgresses[i] != dotProgresses[i]) {
        return true;
      }
    }
    return false;
  }
}
