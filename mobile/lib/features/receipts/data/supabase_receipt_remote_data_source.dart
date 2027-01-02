import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads main-wallet `transactions` (RLS own rows) using each receipt's own
/// snapshot fields for location, coordinates, and auth method.
class SupabaseReceiptRemoteDataSource implements ReceiptRemoteDataSource {
  SupabaseReceiptRemoteDataSource({required this._client});

  final SupabaseClient _client;

  @override
  Future<List<ReceiptRecord>> fetchReceiptsForUser(String userId) async {
    final walletRow = await _client
        .from('wallets')
        .select('id')
        .eq('user_id', userId)
        .isFilter('family_member_id', null)
        .single();
    final walletId = walletRow['id'] as String?;
    if (walletId == null || walletId.isEmpty) {
      return const [];
    }

    final rows = await _client
        .from('transactions')
        .select(
          'id,wallet_id,type,status,amount,balance_after,merchant_name,'
          'kiosk_id,merchant_location,latitude,longitude,auth_method,'
          'reference,created_at',
        )
        .eq('wallet_id', walletId)
        .isFilter('family_member_id', null)
        .order('created_at', ascending: false);

    return rows
        .map((row) {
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
                : _titleForType(type),
            kioskId: row['kiosk_id'] as String?,
            merchantLocation: row['merchant_location'] as String?,
            latitude: _toDouble(row['latitude']),
            longitude: _toDouble(row['longitude']),
            authMethod: row['auth_method'] as String?,
            issuedAt:
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                DateTime.now(),
            isCachedOffline: true,
          );
        })
        .toList(growable: false);
  }

  double? _toDouble(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse('$value');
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
