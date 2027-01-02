import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Grows a newly arrived activity row in over `600 ms` with a fading `#FFEDD5`
/// tint, or renders immediately when [animateIn] is false or reduced motion is on.
class AnimatedActivityTile extends StatefulWidget {
  const AnimatedActivityTile({
    super.key,
    required this.animateIn,
    required this.child,
    this.onAnimationComplete,
  });

  final bool animateIn;
  final Widget child;
  final VoidCallback? onAnimationComplete;

  @override
  State<AnimatedActivityTile> createState() => _AnimatedActivityTileState();
}

class _AnimatedActivityTileState extends State<AnimatedActivityTile>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _curved;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      if (AppMotion.reduceMotionOf(context)) {
        final controller = _controller;
        if (controller != null &&
            (controller.isAnimating || controller.value < 1.0)) {
          controller.stop();
          controller.value = 1.0;
        }
      }
      return;
    }
    _initialized = true;
    if (!widget.animateIn || AppMotion.reduceMotionOf(context)) {
      if (widget.animateIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onAnimationComplete?.call();
        });
      }
      return;
    }
    final controller = AnimationController(
      vsync: this,
      duration: AppMotion.activityRowGrowDuration,
    );
    _controller = controller;
    _curved = CurvedAnimation(
      parent: controller,
      curve: AppMotion.activityRowGrowCurve,
    );
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onAnimationComplete?.call();
      }
    });
    controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = _curved;
    if (curved == null) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, builtChild) {
        final t = curved.value;
        final bgColor = Color.lerp(AppColors.tint, Colors.transparent, t);
        return SizeTransition(
          sizeFactor: curved,
          alignment: Alignment.topCenter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: builtChild,
          ),
        );
      },
    );
  }
}
