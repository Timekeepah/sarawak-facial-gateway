import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';

/// In-memory synthetic implementation of [NotificationRepository].
class FakeNotificationRepository implements NotificationRepository {
  final List<AppNotification> _items = [
    AppNotification(
      id: 'ntf-1',
      title: 'Payment of MYR 14.50 at Demo Waterfront Kiosk',
      body: 'Face + PIN payment completed. Balance: MYR 245.50.',
      createdAt: DateTime(2027, 1, 1, 9, 15),
      isRead: false,
    ),
    AppNotification(
      id: 'ntf-2',
      title: 'Wallet topped up',
      body: 'MYR 300.00 added to your wallet.',
      createdAt: DateTime(2026, 12, 30, 14, 5),
      isRead: true,
    ),
  ];

  @override
  Future<List<AppNotification>> listNotifications({String? userId}) async =>
      List<AppNotification>.unmodifiable(_items);

  @override
  Future<void> markAsRead(String id, {String? userId}) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      _items[index] = _items[index].copyWith(isRead: true);
    }
  }

  @override
  Future<void> recordAlert({
    required String userId,
    required String id,
    required String title,
    required String body,
    required DateTime createdAt,
  }) async {
    if (_items.any((item) => item.id == id)) {
      return;
    }
    _items.insert(
      0,
      AppNotification(
        id: id,
        title: title,
        body: body,
        createdAt: createdAt,
        isRead: false,
      ),
    );
  }
}
