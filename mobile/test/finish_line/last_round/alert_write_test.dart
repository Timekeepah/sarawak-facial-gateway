import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

class Receipts extends Mock implements ReceiptRepository {}

ReceiptLoadResult rows(List<ReceiptRecord> items) =>
    ReceiptLoadResult(receipts: items, isOffline: false);

// Hold the queued write until sign-out has cleared this account.
class SlowAlerts extends SfgLocalDb {
  SlowAlerts()
    : super(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
  final started = Completer<void>(), resume = Completer<void>();
  @override
  Future<void> upsertAlertForUser(String id, Map<String, Object?> row) async {
    started.complete();
    await resume.future;
    await super.upsertAlertForUser(id, row);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('4 logout during durable alert write drops alert and popup', () async {
    final d = SlowAlerts();
    addTearDown(d.close);
    final s = FakeLocalNotificationService(), repo = Receipts();
    var result = rows([]);
    String? who = 'A';
    when(() => repo.loadReceipts(userId: 'A')).thenAnswer((_) async => result);
    final p = TransactionNotificationPoller(
      receiptRepository: repo,
      notificationService: s,
      notificationRepository: SqliteNotificationRepository(
        localDb: d,
        currentUserIdProvider: () => who,
      ),
    );
    addTearDown(p.stop);
    await p.start(userId: who);
    result = rows([receipt('A')]);
    final poll = p.pollNow();
    await d.started.future.timeout(const Duration(seconds: 5));
    p.stop();
    who = null;
    await d.deleteAllDataForUser('A');
    d.resume.complete();
    await poll;
    expect([s.shown.length, (await d.getAlertsForUser('A')).length], [0, 0]);
  });
}
