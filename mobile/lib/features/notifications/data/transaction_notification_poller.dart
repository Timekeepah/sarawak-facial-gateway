import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Foreground-only poller matching `CONTRACT.md` F7:
/// checks for new transactions every 20 seconds and on app resume, raising
/// local notifications for new kiosk payments and top-ups.
class TransactionNotificationPoller with WidgetsBindingObserver {
  TransactionNotificationPoller({
    required this._receiptRepository,
    required this._notificationService,
    this.interval = const Duration(seconds: 20),
  });

  final ReceiptRepository _receiptRepository;
  final LocalNotificationService _notificationService;
  final Duration interval;

  Timer? _timer;
  DateTime? _lastSeenAt;
  final Set<String> _seenIds = <String>{};
  int _notificationId = 100;
  bool _running = false;
  bool _seeded = false;

  /// Begins polling; seeds baseline from current rows so historical items do
  /// not spam notifications on launch.
  Future<void> start({String? userId}) async {
    if (_running) {
      return;
    }
    _running = true;
    WidgetsBinding.instance.addObserver(this);
    await _seedBaseline(userId: userId);
    _scheduleTimer(userId: userId);
  }

  Future<void> _seedBaseline({String? userId}) async {
    if (_seeded) {
      return;
    }
    try {
      final result = await _receiptRepository.loadReceipts(userId: userId);
      for (final item in result.receipts) {
        _seenIds.add(item.id);
        if (_lastSeenAt == null || item.issuedAt.isAfter(_lastSeenAt!)) {
          _lastSeenAt = item.issuedAt;
        }
      }
      _seeded = true;
    } catch (_) {
      // Retry seeding on next poll tick.
    }
  }

  void _scheduleTimer({String? userId}) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) {
      unawaited(pollNow(userId: userId));
    });
  }

  /// Checks once for transactions newer than [_lastSeenAt].
  Future<void> pollNow({String? userId}) async {
    try {
      final result = await _receiptRepository.loadReceipts(userId: userId);
      final ordered = [...result.receipts]
        ..sort((a, b) => a.issuedAt.compareTo(b.issuedAt));
      for (final item in ordered) {
        if (_seenIds.contains(item.id)) {
          continue;
        }
        final isNewer =
            _lastSeenAt == null || item.issuedAt.isAfter(_lastSeenAt!);
        _seenIds.add(item.id);
        if (_lastSeenAt == null || item.issuedAt.isAfter(_lastSeenAt!)) {
          _lastSeenAt = item.issuedAt;
        }
        if (!_seeded || !isNewer) {
          continue;
        }
        if (item.type == 'purchase') {
          await _notificationService.show(
            id: _notificationId++,
            title: 'Payment completed',
            body:
                'Payment of MYR ${item.amountMyr.toStringAsFixed(2)} '
                'at ${item.merchantName}',
          );
        } else if (item.type == 'topup') {
          await _notificationService.show(
            id: _notificationId++,
            title: 'Wallet topped up',
            body: 'Wallet topped up',
          );
        }
      }
      _seeded = true;
    } catch (_) {
      // Transient offline errors never crash foreground polling.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_running) {
      return;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(pollNow());
      _scheduleTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void stop() {
    if (!_running) {
      return;
    }
    _running = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
