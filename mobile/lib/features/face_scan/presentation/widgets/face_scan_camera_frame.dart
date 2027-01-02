import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Camera window surrounded by three pose progress arches, with a bounded
/// checking scan line and an all-three-accepted completion tick.
///
/// Every moving layer sits in its own [IgnorePointer], [ExcludeSemantics], and
/// [RepaintBoundary] so camera controls are never blocked and the preview is
/// never slowed.
class FaceScanCameraFrame extends StatefulWidget {
  const FaceScanCameraFrame({
    super.key,
    required this.acceptedPoses,
    required this.isChecking,
    required this.allAccepted,
    required this.hasError,
    required this.cameraContent,
  });

  final List<String> acceptedPoses;
  final bool isChecking;
  final bool allAccepted;
  final bool hasError;
  final Widget cameraContent;

  @override
  State<FaceScanCameraFrame> createState() => _FaceScanCameraFrameState();
}

class _FaceScanCameraFrameState extends State<FaceScanCameraFrame>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Inner -> outer: front, right, left.
  static const List<String> _poseOrder = <String>['front', 'right', 'left'];

  late final List<AnimationController> _archControllers;
  late final AnimationController _tickController;
  late final AnimationController _sweepController;

  bool _initialized = false;
  bool _isResumed = true;
  bool _isSweeping = false;
  int _sweepCount = 0;

  bool get _showTick => widget.allAccepted && !widget.hasError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _archControllers = List<AnimationController>.generate(
      _poseOrder.length,
      (index) => AnimationController(
        vsync: this,
        duration: AppMotion.faceArchDrawDuration,
        value: widget.acceptedPoses.contains(_poseOrder[index]) ? 1.0 : 0.0,
      ),
      growable: false,
    );
    _tickController = AnimationController(
      vsync: this,
      duration: AppMotion.faceTickDrawDuration,
      value: _showTick ? 1.0 : 0.0,
    );
    _sweepController = AnimationController(
      vsync: this,
      duration: AppMotion.faceCheckingSweepDuration,
    )..addStatusListener(_onSweepStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotionOf(context)) {
      _initialized = true;
      _isSweeping = false;
      _sweepCount = 0;
      _sweepController.stop();
      _sweepController.value = 0.0;
      for (var i = 0; i < _poseOrder.length; i++) {
        _archControllers[i].stop();
        _archControllers[i].value = widget.acceptedPoses.contains(_poseOrder[i])
            ? 1.0
            : 0.0;
      }
      _tickController.stop();
      _tickController.value = _showTick ? 1.0 : 0.0;
      return;
    }
    if (_initialized) {
      return;
    }
    _initialized = true;
    if (widget.isChecking) {
      _startSweep();
    }
  }

  @override
  void didUpdateWidget(covariant FaceScanCameraFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduce = AppMotion.reduceMotionOf(context);
    final wasShowingTick = oldWidget.allAccepted && !oldWidget.hasError;

    // If a new capture starts while an already-accepted arch is still drawing,
    // finish that arch immediately so a fast second tap never lags.
    if (widget.isChecking && !oldWidget.isChecking) {
      for (var i = 0; i < _poseOrder.length; i++) {
        if (oldWidget.acceptedPoses.contains(_poseOrder[i]) &&
            _archControllers[i].value < 1.0) {
          _archControllers[i].value = 1.0;
        }
      }
    }

    for (var i = 0; i < _poseOrder.length; i++) {
      final poseId = _poseOrder[i];
      final nowAccepted = widget.acceptedPoses.contains(poseId);
      final wasAccepted = oldWidget.acceptedPoses.contains(poseId);
      if (nowAccepted && !wasAccepted) {
        if (reduce) {
          _archControllers[i].value = 1.0;
        } else {
          _archControllers[i].forward(from: 0.0);
        }
      } else if (!nowAccepted && wasAccepted) {
        _archControllers[i].stop();
        _archControllers[i].value = 0.0;
      }
    }

    if (_showTick && !wasShowingTick) {
      if (reduce) {
        _tickController.value = 1.0;
      } else {
        _tickController.forward(from: 0.0);
      }
    } else if (!_showTick) {
      _tickController.stop();
      _tickController.value = 0.0;
    }

    if (widget.isChecking && !oldWidget.isChecking) {
      if (!reduce && _isResumed) {
        _startSweep();
      }
    } else if (!widget.isChecking && oldWidget.isChecking) {
      _stopSweep();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    if (!_isResumed) {
      _stopSweep();
    } else if (widget.isChecking &&
        mounted &&
        !AppMotion.reduceMotionOf(context)) {
      _startSweep();
    }
  }

  void _startSweep() {
    if (_isSweeping || !mounted) {
      return;
    }
    setState(() {
      _isSweeping = true;
      _sweepCount = 0;
    });
    _sweepController.forward(from: 0.0);
  }

  void _stopSweep() {
    final hadActivity =
        _isSweeping ||
        _sweepCount != 0 ||
        _sweepController.isAnimating ||
        _sweepController.value != 0.0;
    if (!hadActivity) {
      return;
    }
    // Clear sweeping state BEFORE stopping/resetting so _onSweepStatus cannot
    // restart the controller on AnimationStatus.dismissed.
    _isSweeping = false;
    _sweepCount = 0;
    _sweepController.stop();
    _sweepController.value = 0.0;
    if (mounted) {
      setState(() {});
    }
  }

  void _onSweepStatus(AnimationStatus status) {
    if (!_isSweeping || !mounted) {
      return;
    }
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _sweepCount++;
      if (_sweepCount >= AppMotion.faceCheckingMaxSweeps) {
        _stopSweep();
        return;
      }
      if (status == AnimationStatus.completed) {
        _sweepController.reverse();
      } else {
        _sweepController.forward();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sweepController.removeStatusListener(_onSweepStatus);
    for (final controller in _archControllers) {
      controller.dispose();
    }
    _tickController.dispose();
    _sweepController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mergedArches = Listenable.merge(_archControllers);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SizedBox(
          width: double.infinity,
          height: 241,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Outer three pose arches (7 dp thick, round ends, 14 dp apart).
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: mergedArches,
                        builder: (context, _) {
                          final progresses = _archControllers
                              .map(
                                (c) => AppMotion.faceArchDrawCurve.transform(
                                  c.value,
                                ),
                              )
                              .toList(growable: false);
                          return CustomPaint(
                            key: const Key('face_scan_arches'),
                            painter: FacePoseArchesPainter(
                              archProgresses: progresses,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              // Camera window inset inside the three arches.
              Positioned(
                left: 41,
                right: 41,
                top: 41,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(22),
                    border: widget.hasError
                        ? Border.all(color: AppColors.red, width: 4)
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.cameraContent,
                      // Bounded light line while checking face & liveness.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _sweepController,
                                builder: (context, _) {
                                  return CustomPaint(
                                    key: const Key('face_scan_checking_line'),
                                    painter: FaceCheckingLinePainter(
                                      sweepProgress: _sweepController.value,
                                      isSweeping: _isSweeping,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Completion tick drawn once all 3 poses are accepted.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _tickController,
                                builder: (context, _) {
                                  final p = AppMotion.faceTickDrawCurve
                                      .transform(_tickController.value);
                                  return CustomPaint(
                                    key: const Key('face_scan_complete_tick'),
                                    painter: FaceCompleteTickPainter(
                                      tickProgress: p,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints three concentric pose arches (`front`, `right`, `left`) around the
/// camera window. Unaccepted tracks are `#FFEDD5`; accepted portions draw in
/// `#EA580C`.
class FacePoseArchesPainter extends CustomPainter {
  const FacePoseArchesPainter({required this.archProgresses});

  final List<double> archProgresses;

  Path _buildArch(Rect outer, double inset, double bottom) {
    final left = outer.left + inset;
    final right = outer.right - inset;
    final top = outer.top + inset;
    final width = right - left;
    final radius = (width / 2).clamp(0.0, 999.0);
    return Path()
      ..moveTo(left, bottom)
      ..lineTo(left, top + radius)
      ..arcToPoint(Offset(right, top + radius), radius: Radius.circular(radius))
      ..lineTo(right, bottom);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Inner -> outer: front (33.5), right (19.5), left (5.5), 14 dp apart.
    const insets = <double>[33.5, 19.5, 5.5];
    final bottom = size.height - 4;

    final trackPaint = Paint()
      ..color = AppColors.tint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;
    final activePaint = Paint()
      ..color = AppColors.door
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < insets.length; i++) {
      final path = _buildArch(rect, insets[i], bottom);
      canvas.drawPath(path, trackPaint);

      final progress = i < archProgresses.length
          ? archProgresses[i].clamp(0.0, 1.0)
          : 0.0;
      if (progress <= 0.0) {
        continue;
      }
      if (progress >= 0.999) {
        canvas.drawPath(path, activePaint);
        continue;
      }
      for (final metric in path.computeMetrics()) {
        final partial = metric.extractPath(0.0, metric.length * progress);
        canvas.drawPath(partial, activePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FacePoseArchesPainter oldDelegate) {
    if (oldDelegate.archProgresses.length != archProgresses.length) {
      return true;
    }
    for (var i = 0; i < archProgresses.length; i++) {
      if (oldDelegate.archProgresses[i] != archProgresses[i]) {
        return true;
      }
    }
    return false;
  }
}

/// Paints a single horizontal light line moving over the camera window while a
/// frame is being checked.
class FaceCheckingLinePainter extends CustomPainter {
  const FaceCheckingLinePainter({
    required this.sweepProgress,
    required this.isSweeping,
  });

  final double sweepProgress;
  final bool isSweeping;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isSweeping) {
      return;
    }
    final y = 16.0 + (size.height - 32.0) * sweepProgress.clamp(0.0, 1.0);
    final bandRect = Rect.fromLTWH(0, y - 14, size.width, 28);
    final glowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.paper.withValues(alpha: 0.0),
          AppColors.paper.withValues(alpha: 0.28),
          AppColors.paper.withValues(alpha: 0.0),
        ],
      ).createShader(bandRect);
    canvas.drawRect(bandRect, glowPaint);

    final linePaint = Paint()
      ..color = AppColors.paper.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), linePaint);
  }

  @override
  bool shouldRepaint(covariant FaceCheckingLinePainter oldDelegate) =>
      oldDelegate.sweepProgress != sweepProgress ||
      oldDelegate.isSweeping != isSweeping;
}

/// Draws a checkmark over the camera window once all three poses are accepted.
class FaceCompleteTickPainter extends CustomPainter {
  const FaceCompleteTickPainter({required this.tickProgress});

  final double tickProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = tickProgress.clamp(0.0, 1.0);
    if (p <= 0.0) {
      return;
    }
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      36,
      Paint()..color = AppColors.green.withValues(alpha: 0.9 * p),
    );
    final tickPath = Path()
      ..moveTo(center.dx - 16, center.dy + 1)
      ..lineTo(center.dx - 4, center.dy + 13)
      ..lineTo(center.dx + 18, center.dy - 12);
    final tickPaint = Paint()
      ..color = AppColors.paper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (p >= 0.999) {
      canvas.drawPath(tickPath, tickPaint);
      return;
    }
    for (final metric in tickPath.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0.0, metric.length * p), tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant FaceCompleteTickPainter oldDelegate) =>
      oldDelegate.tickProgress != tickProgress;
}
