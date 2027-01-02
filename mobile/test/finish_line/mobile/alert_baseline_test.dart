import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class _Receipts extends Mock implements ReceiptRepository {}

ReceiptRecord _purchase(int minute) => ReceiptRecord(
  id: 'tx-$minute',
  userId: 'A',
  reference: 'synthetic-$minute',
  merchantName: 'Merchant $minute',
  amountMyr: 1,
  issuedAt: DateTime.utc(2026, 1, 1, 0, minute),
  status: 'completed',
  type: 'purchase',
  isCachedOffline: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Lead F: offline empty startup must not turn history into alerts',
    () async {
      final receipts = _Receipts();
      var result = const ReceiptLoadResult(receipts: [], isOffline: true);
      when(() => receipts.loadReceipts(userId: 'A'))
          .thenAnswer((_) async => result);
      final system = FakeLocalNotificationService();
      final poller = TransactionNotificationPoller(
        receiptRepository: receipts,
        notificationService: system,
      );
      addTearDown(poller.stop);
      await poller.start(userId: 'A');
      await poller.pollNow(userId: 'A');
      result = ReceiptLoadResult(
        receipts: [_purchase(2), _purchase(1)],
        isOffline: false,
      );
      await poller.pollNow(userId: 'A');
      final historicalAlerts = system.shown.length;
      result = ReceiptLoadResult(
        receipts: [_purchase(3), ...result.receipts],
        isOffline: false,
      );
      await poller.pollNow(userId: 'A');
      await poller.pollNow(userId: 'A');
      expect(
        [historicalAlerts, system.shown.length],
        [0, 1],
        reason: 'Seed silently at first online load, then notify exactly once for the next purchase.',
      );
      expect(system.shown.single.body, contains('Merchant 3'));
    },
  );
}
