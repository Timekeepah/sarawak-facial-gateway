import 'package:sfg_mobile/core/models/session_epoch.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';

/// Per-user SQLite-backed [NotificationRepository] used in live mode.
///
/// Never exposes sample notifications or another user's alerts.
class SqliteNotificationRepository implements NotificationRepository {
  SqliteNotificationRepository({
    required this._localDb,
    required this._currentUserIdProvider,
    this._sessionEpoch,
  });

  final SfgLocalDb _localDb;
  final String? Function() _currentUserIdProvider;
  final SessionEpoch? _sessionEpoch;

  String? _resolveUserId(String? userId) {
    final candidate = userId ?? _currentUserIdProvider();
    if (candidate == null || candidate.isEmpty) {
      return null;
    }
    return candidate;
  }

  @override
  Future<List<AppNotification>> listNotifications({String? userId}) async {
    final resolvedUserId = _resolveUserId(userId);
    if (resolvedUserId == null) {
      return const [];
    }
    final rows = await _localDb.getAlertsForUser(resolvedUserId);
    return rows
        .map(
          (row) => AppNotification(
            id: row['id'] as String? ?? '',
            title: row['title'] as String? ?? '',
            body: row['body'] as String? ?? '',
            createdAt:
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
            isRead: (row['is_read'] as num?)?.toInt() == 1,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markAsRead(String id, {String? userId}) async {
    final resolvedUserId = _resolveUserId(userId);
    if (resolvedUserId == null) {
      return;
    }
    await _localDb.markAlertReadForUser(resolvedUserId, id);
  }

  @override
  Future<void> recordAlert({
    required String userId,
    required String id,
    required String title,
    required String body,
    required DateTime createdAt,
  }) async {
    if (userId.isEmpty || id.isEmpty) {
      return;
    }
    final capturedEpoch = _sessionEpoch?.current;
    final dbEpoch = _localDb.writeEpochForUser(userId);
    bool isCurrent() {
      if (_currentUserIdProvider() != userId) {
        return false;
      }
      if (_localDb.writeEpochForUser(userId) != dbEpoch) {
        return false;
      }
      final epoch = _sessionEpoch;
      return epoch == null || epoch.current == capturedEpoch;
    }

    if (!isCurrent()) {
      return;
    }
    await SfgLocalDb.runWithWriteGuard(
      isCurrent,
      () => _localDb.upsertAlertForUser(userId, {
        'id': id,
        'title': title,
        'body': body,
        'created_at': createdAt.toUtc().toIso8601String(),
        'is_read': 0,
      }),
    );
  }
}
