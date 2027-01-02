import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';

class NotificationsState extends Equatable {
  const NotificationsState({
    this.isLoading = false,
    this.items = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final List<AppNotification> items;
  final String? errorMessage;

  @override
  List<Object?> get props => [isLoading, items, errorMessage];
}

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({required this._notificationRepository})
    : super(const NotificationsState());

  final NotificationRepository _notificationRepository;
  String? _activeUserId;
  int _generation = 0;

  Future<void> loadNotifications({String? userId}) async {
    final gen = ++_generation;
    final resolvedUserId = userId ?? _activeUserId;
    _activeUserId = resolvedUserId;
    emit(const NotificationsState(isLoading: true));
    try {
      final items = await _notificationRepository.listNotifications(
        userId: resolvedUserId,
      );
      if (isClosed || gen != _generation) {
        return;
      }
      emit(NotificationsState(items: items));
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        const NotificationsState(errorMessage: 'Unable to load notifications.'),
      );
    }
  }

  Future<void> markAsRead(String id, {String? userId}) async {
    final gen = _generation;
    final resolvedUserId = userId ?? _activeUserId;
    await _notificationRepository.markAsRead(id, userId: resolvedUserId);
    if (isClosed || gen != _generation) {
      return;
    }
    final items = await _notificationRepository.listNotifications(
      userId: resolvedUserId,
    );
    if (isClosed || gen != _generation) {
      return;
    }
    emit(NotificationsState(items: items));
  }

  void clear() {
    _generation++;
    _activeUserId = null;
    emit(const NotificationsState());
  }
}
