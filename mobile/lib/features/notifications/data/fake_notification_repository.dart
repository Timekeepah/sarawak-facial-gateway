import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';

/// In-memory synthetic implementation of [NotificationRepository].
class FakeNotificationRepository implements NotificationRepository {
  final List<AppNotification> _items = [
    AppNotification(
      id: 'ntf-1',
      title: 'Welcome to SFG Mobile',
      body: 'Local notifications will trigger here once the plugin is wired.',
      createdAt: DateTime(2027, 1, 1, 8, 30),
      isRead: false,
    ),
    AppNotification(
      id: 'ntf-2',
      title: 'Offline receipt cache ready',
      body:
          'Demo receipts can be inspected without a live database connection.',
      createdAt: DateTime(2026, 12, 31, 18, 0),
      isRead: true,
    ),
  ];

  @override
  Future<List<AppNotification>> listNotifications() async =>
      List<AppNotification>.unmodifiable(_items);

  @override
  Future<void> markAsRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      _items[index] = _items[index].copyWith(isRead: true);
    }
  }
}
