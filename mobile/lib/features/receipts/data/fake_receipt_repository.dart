import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// In-memory synthetic implementation of [ReceiptRepository].
class FakeReceiptRepository implements ReceiptRepository {
  FakeReceiptRepository({this.isOffline = false});

  bool isOffline;

  final List<ReceiptRecord> _records = [
    ReceiptRecord(
      id: 'rcp-001',
      userId: 'demo-citizen-001',
      reference: 'SFG-DEMO-1001',
      type: 'purchase',
      merchantName: 'Demo Waterfront Kiosk',
      merchantLocation: 'Kuching Waterfront',
      kioskId: 'SFG-KIOSK-001',
      latitude: 1.5588,
      longitude: 110.3446,
      amountMyr: 14.50,
      balanceAfter: 245.50,
      status: 'COMPLETED',
      authMethod: 'face_and_pin',
      issuedAt: DateTime(2027, 1, 1, 9, 15),
      isCachedOffline: true,
    ),
    ReceiptRecord(
      id: 'rcp-002',
      userId: 'demo-citizen-001',
      reference: 'SFG-DEMO-1002',
      type: 'purchase',
      merchantName: 'Demo Samarahan Hub Kiosk',
      merchantLocation: 'Kota Samarahan',
      kioskId: 'kiosk-kch-02',
      latitude: 1.4648,
      longitude: 110.4272,
      amountMyr: 40.00,
      balanceAfter: 260.00,
      status: 'COMPLETED',
      authMethod: 'face_and_pin',
      issuedAt: DateTime(2026, 12, 31, 17, 40),
      isCachedOffline: true,
    ),
    ReceiptRecord(
      id: 'rcp-003',
      userId: 'demo-citizen-001',
      reference: 'SFG-DEMO-1003',
      type: 'topup',
      merchantName: 'Wallet Top-Up',
      amountMyr: 300.00,
      balanceAfter: 300.00,
      status: 'COMPLETED',
      authMethod: 'app_topup',
      issuedAt: DateTime(2026, 12, 30, 14, 5),
      isCachedOffline: false,
    ),
  ];

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async {
    final scoped = await listReceipts(userId: userId);
    return ReceiptLoadResult(receipts: scoped, isOffline: isOffline);
  }

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async {
    if (userId == null) {
      return List<ReceiptRecord>.unmodifiable(_records);
    }
    return _records
        .where((record) => record.userId == userId)
        .toList(growable: false);
  }

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async {
    for (final record in _records) {
      if (record.id == id && (userId == null || record.userId == userId)) {
        return record;
      }
    }
    return null;
  }

  @override
  Future<void> syncReceipts({String? userId}) async {}
}
