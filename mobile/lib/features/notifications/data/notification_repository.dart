import 'package:equatable/equatable.dart';

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  List<Object?> get props => [id, title, body, createdAt, isRead];
}

/// Data-source contract for local and remote notifications inbox.
abstract interface class NotificationRepository {
  Future<List<AppNotification>> listNotifications({String? userId});

  Future<void> markAsRead(String id, {String? userId});

  Future<void> recordAlert({
    required String userId,
    required String id,
    required String title,
    required String body,
    required DateTime createdAt,
  });
}
