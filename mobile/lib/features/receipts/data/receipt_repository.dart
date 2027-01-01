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
  });

  final String id;
  final String reference;
  final String merchantName;
  final double amountMyr;
  final String status;
  final DateTime issuedAt;
  final bool isCachedOffline;

  @override
  List<Object?> get props => [
    id,
    reference,
    merchantName,
    amountMyr,
    status,
    issuedAt,
    isCachedOffline,
  ];
}

/// Data-source contract for transaction receipts and offline cache sync.
abstract interface class ReceiptRepository {
  Future<List<ReceiptRecord>> listReceipts();

  Future<ReceiptRecord?> getReceiptById(String id);

  Future<void> syncReceipts();
}
