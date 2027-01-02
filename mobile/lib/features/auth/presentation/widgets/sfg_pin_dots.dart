import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Six-dot PIN progress row with pop-in on entry, a single wave at six
/// digits, and a short horizontal shake when [shakeToken] increments.
class SfgPinDots extends StatefulWidget {
  const SfgPinDots({
    super.key,
    this.rowKey,
    required this.length,
    this.maxLength = 6,
    required this.shakeToken,
  });

  final Key? rowKey;
  final int length;
  final int maxLength;
  final int shakeToken;

  @override
  State<SfgPinDots> createState() => _SfgPinDotsState();
}

class _SfgPinDotsState extends State<SfgPinDots> with TickerProviderStateMixin {
  late final List<AnimationController> _popControllers;
  late final AnimationController _waveController;
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _popControllers = List<AnimationController>.generate(
      widget.maxLength,
      (index) => AnimationController(
        vsync: this,
        duration: AppMotion.pinDotPopDuration,
        value: index < widget.length ? 1.0 : 0.0,
      ),
      growable: false,
    );
    _waveController = AnimationController(
      vsync: this,
      duration: AppMotion.pinWaveDuration,
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: AppMotion.pinShakeDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotionOf(context)) {
      for (var i = 0; i < _popControllers.length; i++) {
        _popControllers[i].stop();
        _popControllers[i].value = i < widget.length ? 1.0 : 0.0;
      }
      _waveController.stop();
      _waveController.value = 0.0;
      _shakeController.stop();
      _shakeController.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant SfgPinDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduce = AppMotion.reduceMotionOf(context);

    if (widget.length > oldWidget.length) {
      for (
        var i = oldWidget.length;
        i < widget.length && i < _popControllers.length;
        i++
      ) {
        if (reduce) {
          _popControllers[i].value = 1.0;
        } else {
          _popControllers[i].forward(from: 0.0);
        }
      }
    } else if (widget.length < oldWidget.length) {
      for (
        var i = widget.length;
        i < oldWidget.length && i < _popControllers.length;
        i++
      ) {
        _popControllers[i].value = 0.0;
      }
      _waveController.stop();
      _waveController.value = 0.0;
    }

    if (widget.length == widget.maxLength &&
        oldWidget.length < widget.maxLength) {
      if (reduce) {
        _waveController.value = 0.0;
      } else {
        _waveController.forward(from: 0.0);
      }
    }

    if (widget.shakeToken != oldWidget.shakeToken) {
      if (reduce) {
        _shakeController.value = 0.0;
      } else {
        _shakeController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _popControllers) {
      controller.dispose();
    }
    _waveController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  double _waveLiftForIndex(int index, double t) {
    if (t <= 0.0 || t >= 1.0) {
      return 0.0;
    }
    final center = index / math.max(1, widget.maxLength - 1);
    // Smooth bump passing left-to-right across the row.
    const window = 0.38;
    final distance = (t - center * 0.72 - 0.14).abs();
    if (distance >= window) {
      return 0.0;
    }
    final normalized = 1.0 - (distance / window);
    final eased = AppMotion.pinWaveCurve.transform(normalized);
    return -6.0 * eased;
  }

  double _shakeOffset(double t) {
    if (t <= 0.0 || t >= 1.0) {
      return 0.0;
    }
    final eased = AppMotion.pinShakeCurve.transform(t);
    return math.sin(eased * 6.0 * math.pi) * (1.0 - eased) * 10.0;
  }

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge([
      ..._popControllers,
      _waveController,
      _shakeController,
    ]);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: merged,
        builder: (context, _) {
          final dx = _shakeOffset(_shakeController.value);
          return Transform.translate(
            key: const Key('pin_dots_shake_transform'),
            offset: Offset(dx, 0),
            child: Row(
              key: widget.rowKey,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.maxLength; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  _buildDot(i),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDot(int index) {
    final filled = index < widget.length;
    final popT = _popControllers[index].value;
    final popScale = !filled
        ? 1.0
        : (popT >= 1.0
              ? 1.0
              : 0.6 + 0.4 * AppMotion.pinDotPopCurve.transform(popT));
    final dy = _waveLiftForIndex(index, _waveController.value);

    return Transform.translate(
      key: Key('pin_dot_transform_$index'),
      offset: Offset(0, dy),
      child: Transform.scale(
        key: Key('pin_dot_scale_$index'),
        scale: popScale,
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.lintel : AppColors.paper,
            border: Border.all(
              color: filled ? AppColors.lintel : AppColors.grey500,
              width: 2.5,
            ),
          ),
        ),
      ),
    );
  }
}
