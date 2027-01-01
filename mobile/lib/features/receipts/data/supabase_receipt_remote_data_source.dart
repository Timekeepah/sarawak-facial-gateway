import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads `transactions` (RLS own rows) and joins kiosk coordinates by `kiosk_id`.
class SupabaseReceiptRemoteDataSource implements ReceiptRemoteDataSource {
  SupabaseReceiptRemoteDataSource({
    required this._client,
    required this._kioskRepository,
  });

  final SupabaseClient _client;
  final KioskRepository _kioskRepository;

  @override
  Future<List<ReceiptRecord>> fetchReceiptsForUser(String userId) async {
    final rows = await _client
        .from('transactions')
        .select(
          'id,type,status,amount,balance_after,merchant_name,kiosk_id,'
          'auth_method,reference,created_at',
        )
        .isFilter('family_member_id', null)
        .order('created_at', ascending: false);

    Map<String, KioskLocation> kiosksById = const {};
    try {
      final kiosks = await _kioskRepository.listKiosks();
      kiosksById = {for (final kiosk in kiosks) kiosk.id: kiosk};
    } catch (_) {
      // Kiosk coordinate lookup is best-effort for receipt enrichment.
    }

    return rows
        .map((row) {
          final kioskId = row['kiosk_id'] as String?;
          final kiosk = kioskId == null ? null : kiosksById[kioskId];
          final type = row['type'] as String? ?? 'purchase';
          final merchantName = row['merchant_name'] as String?;
          return ReceiptRecord(
            id: row['id'] as String,
            userId: userId,
            reference: row['reference'] as String? ?? '',
            type: type,
            status: row['status'] as String? ?? 'COMPLETED',
            amountMyr: double.tryParse('${row['amount']}') ?? 0,
            balanceAfter: double.tryParse('${row['balance_after']}') ?? 0,
            merchantName: merchantName != null && merchantName.isNotEmpty
                ? merchantName
                : (kiosk?.merchantName.isNotEmpty == true
                      ? kiosk!.merchantName
                      : _titleForType(type)),
            kioskId: kioskId,
            merchantLocation: kiosk?.area,
            latitude: kiosk?.latitude,
            longitude: kiosk?.longitude,
            issuedAt:
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                DateTime.now(),
            isCachedOffline: true,
          );
        })
        .toList(growable: false);
  }

  String _titleForType(String type) {
    return switch (type) {
      'topup' => 'Wallet Top-Up',
      'purchase' => 'Kiosk Payment',
      'transfer_in' => 'Transfer Received',
      'transfer_out' => 'Transfer Sent',
      'reversal' => 'Reversal',
      _ => 'Transaction',
    };
  }
}
