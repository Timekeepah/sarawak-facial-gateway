import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// In-memory synthetic implementation of [ReceiptRepository] (swappable for SQLite + Supabase).
class FakeReceiptRepository implements ReceiptRepository {
  final List<ReceiptRecord> _records = [
    ReceiptRecord(
      id: 'rcp-001',
      reference: 'SFG-DEMO-1001',
      merchantName: 'Demo Waterfront Kiosk',
      amountMyr: 14.50,
      status: 'COMPLETED',
      issuedAt: DateTime(2027, 1, 1, 9, 15),
      isCachedOffline: true,
    ),
    ReceiptRecord(
      id: 'rcp-002',
      reference: 'SFG-DEMO-1002',
      merchantName: 'Demo Wallet Top-Up',
      amountMyr: 100.00,
      status: 'COMPLETED',
      issuedAt: DateTime(2026, 12, 31, 17, 40),
      isCachedOffline: true,
    ),
    ReceiptRecord(
      id: 'rcp-003',
      reference: 'SFG-DEMO-1003',
      merchantName: 'Demo Samarahan Hub Kiosk',
      amountMyr: 22.00,
      status: 'PENDING',
      issuedAt: DateTime(2026, 12, 30, 14, 5),
      isCachedOffline: false,
    ),
  ];

  @override
  Future<List<ReceiptRecord>> listReceipts() async => _records;

  @override
  Future<ReceiptRecord?> getReceiptById(String id) async {
    for (final record in _records) {
      if (record.id == id) {
        return record;
      }
    }
    return null;
  }

  @override
  Future<void> syncReceipts() async {
    // No-op in fake mode; SQLite + Supabase sync connects here later.
  }
}
