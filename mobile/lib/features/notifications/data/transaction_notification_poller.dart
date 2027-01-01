import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Foreground-only poller matching `CONTRACT.md` F7:
/// checks for new transactions every 20 seconds and on app resume, saving
/// per-user alerts and raising local notifications for new kiosk payments and top-ups.
class TransactionNotificationPoller with WidgetsBindingObserver {
  TransactionNotificationPoller({
    required this._receiptRepository,
    required this._notificationService,
    this.notificationRepository,
    this.onAlertRecorded,
    this.onBeforePoll,
    this.interval = const Duration(seconds: 20),
  });

  final ReceiptRepository _receiptRepository;
  final LocalNotificationService _notificationService;
  final NotificationRepository? notificationRepository;
  final VoidCallback? onAlertRecorded;
  final Future<bool> Function()? onBeforePoll;
  final Duration interval;

  Timer? _timer;
  DateTime? _lastSeenAt;
  final Set<String> _seenIds = <String>{};
  int _notificationId = 100;
  bool _running = false;
  bool _seeded = false;
  String? _activeUserId;

  /// Whether the poller is currently active.
  bool get isRunning => _running;

  /// Begins polling; seeds baseline from current rows so historical items do
  /// not spam notifications on launch.
  Future<void> start({String? userId}) async {
    if (_running) {
      return;
    }
    _running = true;
    _activeUserId = userId;
    WidgetsBinding.instance.addObserver(this);
    await _seedBaseline(userId: userId);
    if (!_running) {
      return;
    }
    _scheduleTimer(userId: userId);
  }

  bool _isCompleted(ReceiptRecord item) =>
      item.status.trim().toUpperCase() == 'COMPLETED';

  Future<void> _seedBaseline({String? userId}) async {
    if (_seeded) {
      return;
    }
    try {
      final result = await _receiptRepository.loadReceipts(userId: userId);
      for (final item in result.receipts) {
        if (!_isCompleted(item)) {
          continue;
        }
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
      unawaited(pollNow(userId: userId ?? _activeUserId));
    });
  }

  /// Checks once for transactions newer than [_lastSeenAt].
  Future<void> pollNow({String? userId}) async {
    final resolvedUserId = userId ?? _activeUserId;
    if (onBeforePoll != null) {
      try {
        final allowed = await onBeforePoll!();
        if (!allowed) {
          stop();
          return;
        }
      } catch (_) {
        // Keep running on transient check errors.
      }
    }
    if (!_running && onBeforePoll != null) {
      return;
    }

    try {
      final result = await _receiptRepository.loadReceipts(
        userId: resolvedUserId,
      );
      final ordered = [...result.receipts]
        ..sort((a, b) => a.issuedAt.compareTo(b.issuedAt));
      for (final item in ordered) {
        if (!_isCompleted(item)) {
          continue;
        }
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
        String? title;
        String? body;
        if (item.type == 'purchase') {
          title = 'Payment completed';
          body =
              'Payment of MYR ${item.amountMyr.toStringAsFixed(2)} '
              'at ${item.merchantName}';
        } else if (item.type == 'topup') {
          title = 'Wallet topped up';
          body = 'Wallet topped up';
        }
        if (title == null || body == null) {
          continue;
        }

        // Persist the alert per user even if OS notification pop-up fails or is denied.
        final alertRepo = notificationRepository;
        final ownerId = resolvedUserId ?? item.userId;
        if (alertRepo != null && ownerId.isNotEmpty) {
          try {
            await alertRepo.recordAlert(
              userId: ownerId,
              id: item.id,
              title: title,
              body: body,
              createdAt: item.issuedAt,
            );
            onAlertRecorded?.call();
          } catch (_) {
            // Do not prevent local pop-up or next alert.
          }
        }

        try {
          await _notificationService.show(
            id: _notificationId++,
            title: title,
            body: body,
          );
        } catch (_) {
          // Permission denied or platform notification failure should never crash.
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
      unawaited(pollNow(userId: _activeUserId));
      _scheduleTimer(userId: _activeUserId);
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
