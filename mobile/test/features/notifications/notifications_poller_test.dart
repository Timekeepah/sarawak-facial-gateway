import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class _MutableReceiptRepo implements ReceiptRepository {
  List<ReceiptRecord> items = [];

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async =>
      null;

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => items;

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(receipts: items, isOffline: false);

  @override
  Future<void> syncReceipts({String? userId}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('F7 TransactionNotificationPoller', () {
    test(
      'notifies for new purchase and topup and skips historical items',
      () async {
        final repo = _MutableReceiptRepo()
          ..items = [
            ReceiptRecord(
              id: 'old-1',
              reference: 'REF-0',
              type: 'purchase',
              merchantName: 'Old Kiosk',
              amountMyr: 5.00,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 8, 0),
              isCachedOffline: true,
            ),
          ];
        final notifications = FakeLocalNotificationService();
        final poller = TransactionNotificationPoller(
          receiptRepository: repo,
          notificationService: notifications,
          interval: const Duration(seconds: 20),
        );
        addTearDown(poller.stop);

        await poller.start();
        expect(notifications.shown, isEmpty);

        // Add a new kiosk payment and a new top-up.
        repo.items = [
          ...repo.items,
          ReceiptRecord(
            id: 'new-pay',
            reference: 'REF-1',
            type: 'purchase',
            merchantName: 'Waterfront Kiosk',
            amountMyr: 12.50,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 9, 0),
            isCachedOffline: true,
          ),
          ReceiptRecord(
            id: 'new-topup',
            reference: 'REF-2',
            type: 'topup',
            merchantName: 'Wallet Top-Up',
            amountMyr: 50.00,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 9, 1),
            isCachedOffline: true,
          ),
        ];

        await poller.pollNow();
        expect(notifications.shown.length, 2);
        expect(
          notifications.shown[0].body,
          'Payment of MYR 12.50 at Waterfront Kiosk',
        );
        expect(notifications.shown[1].body, 'Wallet topped up');

        // Polling again does not duplicate already-notified transactions.
        await poller.pollNow();
        expect(notifications.shown.length, 2);
      },
    );
  });
}
