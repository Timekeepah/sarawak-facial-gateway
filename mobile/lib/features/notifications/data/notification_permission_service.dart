import 'package:permission_handler/permission_handler.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';

enum NotificationPermissionStatus { granted, denied, permanentlyDenied }

/// Abstraction for asking Android 13+ notification permission once with a reason.
abstract interface class NotificationPermissionService {
  static const String promptedPrefKey = 'notification_permission_prompted';

  Future<bool> hasPrompted();

  Future<void> markPrompted();

  Future<NotificationPermissionStatus> checkStatus();

  Future<NotificationPermissionStatus> requestPermission();
}

/// Device implementation backed by `permission_handler` and `app_prefs` in SQLite.
class DeviceNotificationPermissionService
    implements NotificationPermissionService {
  DeviceNotificationPermissionService({required this._localDb});

  final SfgLocalDb _localDb;

  @override
  Future<bool> hasPrompted() async {
    try {
      final value = await _localDb.getPref(
        NotificationPermissionService.promptedPrefKey,
      );
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markPrompted() async {
    try {
      await _localDb.setPref(
        NotificationPermissionService.promptedPrefKey,
        'true',
      );
    } catch (_) {
      // Non-fatal if prefs write fails.
    }
  }

  @override
  Future<NotificationPermissionStatus> checkStatus() async {
    try {
      return _mapStatus(await Permission.notification.status);
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    try {
      return _mapStatus(await Permission.notification.request());
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
  }

  NotificationPermissionStatus _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isProvisional) {
      return NotificationPermissionStatus.granted;
    }
    if (status.isPermanentlyDenied) {
      return NotificationPermissionStatus.permanentlyDenied;
    }
    return NotificationPermissionStatus.denied;
  }
}

/// Test/fake implementation for widget tests and demo mode.
class FakeNotificationPermissionService
    implements NotificationPermissionService {
  FakeNotificationPermissionService({
    NotificationPermissionStatus initialStatus =
        NotificationPermissionStatus.granted,
    bool initialPrompted = false,
  }) : _status = initialStatus,
       _prompted = initialPrompted;

  NotificationPermissionStatus _status;
  bool _prompted;
  int requestCount = 0;

  @override
  Future<bool> hasPrompted() async => _prompted;

  @override
  Future<void> markPrompted() async {
    _prompted = true;
  }

  @override
  Future<NotificationPermissionStatus> checkStatus() async => _status;

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    requestCount++;
    _status = NotificationPermissionStatus.granted;
    return _status;
  }
}
