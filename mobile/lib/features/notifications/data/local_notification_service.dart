import 'package:equatable/equatable.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class ShownNotification extends Equatable {
  const ShownNotification({
    required this.id,
    required this.title,
    required this.body,
  });

  final int id;
  final String title;
  final String body;

  @override
  List<Object?> get props => [id, title, body];
}

abstract interface class LocalNotificationService {
  Future<void> initialize();
  Future<void> show({
    required int id,
    required String title,
    required String body,
  });
  Future<void> cancelAll();
}

/// System notification wrapper using `flutter_local_notifications` 23.x.
class FlutterLocalNotificationService implements LocalNotificationService {
  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
        'sfg_wallet_alerts',
        'SFG Wallet Alerts',
        channelDescription: 'Payment and top-up notifications.',
        importance: Importance.high,
        priority: Priority.high,
      );

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: _androidDetails),
    );
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }
}

/// Recording fake used in F7 tests.
class FakeLocalNotificationService implements LocalNotificationService {
  final List<ShownNotification> shown = [];
  bool initialized = false;
  int cancelAllCount = 0;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    shown.add(ShownNotification(id: id, title: title, body: body));
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    shown.clear();
  }
}
