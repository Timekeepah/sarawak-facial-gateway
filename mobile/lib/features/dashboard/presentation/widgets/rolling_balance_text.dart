import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

/// Displays the wallet balance and rolls changing digits vertically when the
/// visible amount genuinely changes.
///
/// The first load, hidden balances, hide/show toggles, and reduced-motion mode
/// render the plain [Text] immediately without rolling. At rest the widget is
/// always the exact `Text` with `key: Key('dashboard_balance_text')`.
class RollingBalanceText extends StatefulWidget {
  const RollingBalanceText({
    super.key,
    required this.amount,
    required this.currency,
    required this.hidden,
    required this.style,
  });

  final double? amount;
  final String currency;
  final bool hidden;
  final TextStyle style;

  @override
  State<RollingBalanceText> createState() => _RollingBalanceTextState();
}

class _RollingBalanceTextState extends State<RollingBalanceText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _hasSeenAmount = false;
  double? _lastAmount;
  String _fromText = '';
  String _toText = '';
  bool _rollingUp = true;
  bool _isRolling = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _isRolling = false;
          });
        }
      });

    if (widget.amount != null) {
      _hasSeenAmount = true;
      _lastAmount = widget.amount;
      _fromText = _format(widget.currency, widget.amount!);
      _toText = _fromText;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotionOf(context) &&
        (_isRolling || _controller.isAnimating)) {
      _controller.stop();
      _controller.value = 1.0;
      _isRolling = false;
      _fromText = _toText;
    }
  }

  @override
  void didUpdateWidget(covariant RollingBalanceText oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.amount == null) {
      // Signed out / cleared: reset so next user's first load never rolls.
      _controller.stop();
      _isRolling = false;
      _hasSeenAmount = false;
      _lastAmount = null;
      _fromText = '';
      _toText = '';
      return;
    }

    final nextText = _format(widget.currency, widget.amount!);
    final shouldRoll =
        !widget.hidden &&
        !oldWidget.hidden &&
        _hasSeenAmount &&
        _lastAmount != null &&
        widget.amount != _lastAmount &&
        !AppMotion.reduceMotionOf(context);

    if (!shouldRoll) {
      if (widget.hidden != oldWidget.hidden || !_hasSeenAmount) {
        _controller.stop();
        _isRolling = false;
      }
      _hasSeenAmount = true;
      _lastAmount = widget.amount;
      _fromText = nextText;
      _toText = nextText;
      return;
    }

    // If a roll was already in progress, jump cleanly from its target.
    final prevAmount = _lastAmount!;
    _fromText = _isRolling ? _toText : _format(oldWidget.currency, prevAmount);
    _toText = nextText;
    _lastAmount = widget.amount;
    _rollingUp = widget.amount! > prevAmount;

    final changingCount = _countChangingDigits(_fromText, _toText);
    if (changingCount == 0) {
      _isRolling = false;
      _fromText = nextText;
      return;
    }

    final totalDuration =
        AppMotion.balanceRollDuration +
        AppMotion.balanceDigitStagger * math.max(0, changingCount - 1);
    _controller.duration = totalDuration;
    _isRolling = true;
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _format(String currency, double amount) =>
      '$currency ${amount.toStringAsFixed(2)}';

  String _displayText() {
    if (widget.amount == null) {
      return '${widget.currency} —';
    }
    if (widget.hidden) {
      return '${widget.currency} ••••••';
    }
    return _format(widget.currency, widget.amount!);
  }

  (String prefix, String oldNum, String newNum) _splitAligned(
    String from,
    String to,
  ) {
    final prefix = '${widget.currency} ';
    final rawOld = from.startsWith(prefix)
        ? from.substring(prefix.length)
        : from;
    final rawNew = to.startsWith(prefix) ? to.substring(prefix.length) : to;
    final width = math.max(rawOld.length, rawNew.length);
    return (prefix, rawOld.padLeft(width), rawNew.padLeft(width));
  }

  int _countChangingDigits(String from, String to) {
    final (_, oldNum, newNum) = _splitAligned(from, to);
    var count = 0;
    for (var i = 0; i < oldNum.length; i++) {
      if (oldNum[i] != newNum[i]) {
        count++;
      }
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final displayText = _displayText();
    if (!_isRolling || widget.hidden || widget.amount == null) {
      return Text(
        displayText,
        key: const Key('dashboard_balance_text'),
        style: widget.style,
      );
    }

    final (prefix, oldNum, newNum) = _splitAligned(_fromText, _toText);
    final totalMs =
        (_controller.duration ?? AppMotion.balanceRollDuration).inMilliseconds;
    final rollMs = AppMotion.balanceRollDuration.inMilliseconds;
    final staggerMs = AppMotion.balanceDigitStagger.inMilliseconds;

    var changingIndex = 0;
    final slots = <({String oldChar, String newChar, int order})>[];
    for (var i = 0; i < oldNum.length; i++) {
      final isChanging = oldNum[i] != newNum[i];
      slots.add((
        oldChar: oldNum[i],
        newChar: newNum[i],
        order: isChanging ? changingIndex++ : -1,
      ));
    }

    return Semantics(
      label: _toText,
      excludeSemantics: true,
      child: KeyedSubtree(
        key: const Key('dashboard_balance_rolling'),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final globalT = _controller.value;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(prefix, style: widget.style),
                  for (final slot in slots)
                    slot.order < 0
                        ? Text(slot.newChar, style: widget.style)
                        : _RollingDigitDrum(
                            oldChar: slot.oldChar,
                            newChar: slot.newChar,
                            rollingUp: _rollingUp,
                            progress: _digitProgress(
                              globalT: globalT,
                              totalMs: totalMs,
                              rollMs: rollMs,
                              staggerMs: staggerMs,
                              order: slot.order,
                            ),
                            style: widget.style,
                          ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  double _digitProgress({
    required double globalT,
    required int totalMs,
    required int rollMs,
    required int staggerMs,
    required int order,
  }) {
    final start = (order * staggerMs) / totalMs;
    final end = (order * staggerMs + rollMs) / totalMs;
    if (globalT <= start) {
      return 0.0;
    }
    if (globalT >= end) {
      return 1.0;
    }
    final local = ((globalT - start) / (end - start)).clamp(0.0, 1.0);
    return AppMotion.balanceRollCurve.transform(local);
  }
}

class _RollingDigitDrum extends StatelessWidget {
  const _RollingDigitDrum({
    required this.oldChar,
    required this.newChar,
    required this.rollingUp,
    required this.progress,
    required this.style,
  });

  final String oldChar;
  final String newChar;
  final bool rollingUp;
  final double progress;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final lineHeight = (style.fontSize ?? 48) * (style.height ?? 1.15);
    final oldOffset = rollingUp
        ? -progress * lineHeight
        : progress * lineHeight;
    final newOffset = rollingUp
        ? (1.0 - progress) * lineHeight
        : -(1.0 - progress) * lineHeight;

    return ClipRect(
      child: Stack(
        children: [
          // Keeps the slot sized cleanly to the incoming glyph.
          Opacity(
            opacity: 0.0,
            child: Text(newChar.trim().isEmpty ? '0' : newChar, style: style),
          ),
          Transform.translate(
            offset: Offset(0, oldOffset),
            child: Opacity(
              opacity: (1.0 - progress).clamp(0.0, 1.0),
              child: Text(oldChar, style: style),
            ),
          ),
          Transform.translate(
            offset: Offset(0, newOffset),
            child: Opacity(
              opacity: progress.clamp(0.0, 1.0),
              child: Text(newChar, style: style),
            ),
          ),
        ],
      ),
    );
  }
}
