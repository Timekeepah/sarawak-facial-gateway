import 'package:equatable/equatable.dart';

class ReceiptRecord extends Equatable {
  const ReceiptRecord({
    required this.id,
    required this.reference,
    required this.merchantName,
    required this.amountMyr,
    required this.status,
    required this.issuedAt,
    required this.isCachedOffline,
    this.userId = 'demo-citizen-001',
    this.type = 'purchase',
    this.balanceAfter = 0,
    this.kioskId,
    this.merchantLocation,
    this.latitude,
    this.longitude,
    this.authMethod,
  });

  factory ReceiptRecord.fromDbRow(Map<String, Object?> row) {
    return ReceiptRecord(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      reference: row['reference'] as String? ?? '',
      type: row['type'] as String? ?? 'purchase',
      status: row['status'] as String? ?? 'COMPLETED',
      amountMyr: (row['amount'] as num?)?.toDouble() ?? 0,
      balanceAfter: (row['balance_after'] as num?)?.toDouble() ?? 0,
      merchantName: (row['merchant_name'] as String?)?.isNotEmpty == true
          ? row['merchant_name']! as String
          : _defaultTitleForType(row['type'] as String? ?? 'purchase'),
      kioskId: row['kiosk_id'] as String?,
      merchantLocation: row['merchant_location'] as String?,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      authMethod: row['auth_method'] as String?,
      issuedAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isCachedOffline: true,
    );
  }

  final String id;
  final String userId;
  final String reference;
  final String type;
  final String merchantName;
  final double amountMyr;
  final double balanceAfter;
  final String status;
  final String? kioskId;
  final String? merchantLocation;
  final double? latitude;
  final double? longitude;
  final String? authMethod;
  final DateTime issuedAt;
  final bool isCachedOffline;

  bool get hasCoordinates => latitude != null && longitude != null;
  bool get isCredit =>
      type == 'topup' || type == 'transfer_in' || type == 'reversal';

  Map<String, Object?> toDbRow() {
    return {
      'id': id,
      'user_id': userId,
      'reference': reference,
      'type': type,
      'status': status,
      'amount': amountMyr,
      'balance_after': balanceAfter,
      'merchant_name': merchantName,
      'kiosk_id': kioskId,
      'merchant_location': merchantLocation,
      'latitude': latitude,
      'longitude': longitude,
      'auth_method': authMethod,
      'created_at': issuedAt.toIso8601String(),
    };
  }

  static String _defaultTitleForType(String type) {
    return switch (type) {
      'topup' => 'Wallet Top-Up',
      'purchase' => 'Kiosk Payment',
      'transfer_in' => 'Transfer Received',
      'transfer_out' => 'Transfer Sent',
      'reversal' => 'Reversal',
      _ => 'Transaction',
    };
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    reference,
    type,
    merchantName,
    amountMyr,
    balanceAfter,
    status,
    kioskId,
    merchantLocation,
    latitude,
    longitude,
    authMethod,
    issuedAt,
    isCachedOffline,
  ];
}

class ReceiptLoadResult extends Equatable {
  const ReceiptLoadResult({required this.receipts, required this.isOffline});

  static const String offlineBannerMessage =
      'You are offline. Showing receipts saved on this phone.';

  final List<ReceiptRecord> receipts;
  final bool isOffline;

  @override
  List<Object?> get props => [receipts, isOffline];
}

/// Data-source contract for transaction receipts and offline SQLite cache sync.
abstract interface class ReceiptRepository {
  Future<ReceiptLoadResult> loadReceipts({String? userId});

  Future<List<ReceiptRecord>> listReceipts({String? userId});

  Future<ReceiptRecord?> getReceiptById(String id, {String? userId});

  Future<void> syncReceipts({String? userId});
}
