import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Builds the `/register` route page with the doorway walk-through transition.
///
/// Going forward scales nested doorway arches outward past the screen edges
/// over [AppMotion.doorWalkForwardDuration] (`720 ms`); going back plays it in
/// reverse, shorter ([AppMotion.doorWalkReverseDuration], `420 ms`).
CustomTransitionPage<void> buildDoorWalkRegisterPage({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: AppMotion.resolve(
      context,
      AppMotion.doorWalkForwardDuration,
    ),
    reverseTransitionDuration: AppMotion.resolve(
      context,
      AppMotion.doorWalkReverseDuration,
    ),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (AppMotion.reduceMotionOf(context)) {
        return child;
      }
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, builtChild) {
          final raw = animation.value;
          final t = animation.status == AnimationStatus.reverse
              ? AppMotion.doorWalkCurve.flipped.transform(raw)
              : AppMotion.doorWalkCurve.transform(raw);
          final childScale = 0.94 + (0.06 * t);
          return Stack(
            fit: StackFit.expand,
            children: [
              Transform.scale(scale: childScale, child: builtChild),
              if (t > 0.0 && t < 1.0)
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const Key('door_walk_overlay'),
                        painter: DoorWalkArchesPainter(progress: t),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    },
  );
}

/// Paints three nested doorway arches expanding outward past the viewport.
class DoorWalkArchesPainter extends CustomPainter {
  const DoorWalkArchesPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final fade = (1.0 - t).clamp(0.0, 1.0);
    if (fade <= 0.0) {
      return;
    }

    final cx = size.width / 2;
    final cy = size.height * 0.42;
    final expand = 1.0 + (3.2 * t);

    final baseWidth = size.width * 0.42;
    final baseHeight = size.height * 0.38;

    const specs =
        <(double factor, double strokeWidth, double alpha, bool isDoor)>[
          (1.55, 6.0, 0.38, false),
          (1.25, 5.0, 0.58, true),
          (1.0, 4.0, 0.78, false),
        ];

    for (final spec in specs) {
      final w = baseWidth * spec.$1 * expand;
      final h = baseHeight * spec.$1 * expand;
      final left = cx - w / 2;
      final right = cx + w / 2;
      final radius = w / 2;
      final top = cy - h / 2;
      final bottom = cy + h / 2;

      final path = Path()
        ..moveTo(left, bottom)
        ..lineTo(left, top + radius)
        ..arcToPoint(
          Offset(right, top + radius),
          radius: Radius.circular(radius),
        )
        ..lineTo(right, bottom);

      final color = spec.$4 ? AppColors.door : AppColors.paper;
      final paint = Paint()
        ..color = color.withValues(alpha: spec.$3 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = spec.$2 * (1.0 + 0.5 * t);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DoorWalkArchesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
