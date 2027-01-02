import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 4
  test('stopped poll must not display a payment', () async {
    final repo = Receipts(), delayed = Completer<ReceiptLoadResult>();
    final system = FakeLocalNotificationService();
    when(() => repo.loadReceipts(userId: 'A'))
        .thenAnswer((_) async => rows([]));
    final p = TransactionNotificationPoller(
      receiptRepository: repo,
      notificationService: system,
      onBeforePoll: () async => true,
    );
    addTearDown(p.stop);
    await p.start(userId: 'A');
    when(() => repo.loadReceipts(userId: 'A'))
        .thenAnswer((_) => delayed.future);
    final pending = p.pollNow();
    await pumpEventQueue();
    p.stop();
    delayed.complete(rows([receipt('A')]));
    await pending;
    expect(system.shown, isEmpty);
  });
  // Finding 9
  for (final tied in [true, false]) {
    test(
      tied
          ? 'two transactions at the same instant both notify'
          : 'a pending purchase that completes after a newer one notifies',
      () async {
        final repo = Receipts(), system = FakeLocalNotificationService();
        var result = rows([]);
        when(() => repo.loadReceipts(userId: 'A'))
            .thenAnswer((_) async => result);
        final p = TransactionNotificationPoller(
          receiptRepository: repo,
          notificationService: system,
        );
        addTearDown(p.stop);
        await p.start(userId: 'A');
        result = rows([
          receipt('A', id: '1', status: tied ? 'completed' : 'pending'),
          receipt('A', id: '2', minute: tied ? 1 : 2),
        ]);
        await p.pollNow();
        if (!tied) {
          result = rows([
            receipt('A', id: '1'),
            receipt('A', id: '2', minute: 2),
          ]);
          await p.pollNow();
        }
        expect(system.shown.length, 2);
      },
    );
  }
}
