import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Reveals a receipt from the top down in small discrete steps over `1050 ms`,
/// mimicking a paper slip printing out. Tapping finishes immediately.
///
/// The [child] (including the receipt map) is passed via `AnimatedBuilder.child`
/// so it is built once and never rebuilt per print step.
class ReceiptPrintReveal extends StatefulWidget {
  const ReceiptPrintReveal({super.key, required this.child});

  final Widget child;

  @override
  State<ReceiptPrintReveal> createState() => _ReceiptPrintRevealState();
}

class _ReceiptPrintRevealState extends State<ReceiptPrintReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.receiptPrintDuration,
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
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finishNow() {
    if (_controller.value < 1.0) {
      _controller.value = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, builtChild) {
        final raw = AppMotion.receiptPrintCurve.transform(_controller.value);
        const steps = AppMotion.receiptPrintSteps;
        final factor = raw >= 1.0
            ? 1.0
            : ((raw * steps).ceil() / steps).clamp(1 / steps, 1.0);
        final isPrinting = factor < 1.0;

        return GestureDetector(
          key: const Key('receipt_print_tap_target'),
          behavior: HitTestBehavior.translucent,
          onTap: isPrinting ? _finishNow : null,
          child: ClipRect(
            child: Align(
              key: const Key('receipt_print_align'),
              alignment: Alignment.topCenter,
              heightFactor: factor,
              child: builtChild,
            ),
          ),
        );
      },
    );
  }
}
