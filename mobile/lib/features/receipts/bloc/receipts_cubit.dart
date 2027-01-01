import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class ReceiptsState extends Equatable {
  const ReceiptsState({
    this.isLoading = false,
    this.receipts = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final List<ReceiptRecord> receipts;
  final String? errorMessage;

  @override
  List<Object?> get props => [isLoading, receipts, errorMessage];
}

class ReceiptsCubit extends Cubit<ReceiptsState> {
  ReceiptsCubit({required this._receiptRepository})
    : super(const ReceiptsState());

  final ReceiptRepository _receiptRepository;

  Future<void> loadReceipts() async {
    emit(const ReceiptsState(isLoading: true));
    try {
      final receipts = await _receiptRepository.listReceipts();
      emit(ReceiptsState(receipts: receipts));
    } catch (_) {
      emit(const ReceiptsState(errorMessage: 'Unable to load receipts.'));
    }
  }

  Future<void> syncReceipts() async {
    try {
      await _receiptRepository.syncReceipts();
      final receipts = await _receiptRepository.listReceipts();
      emit(ReceiptsState(receipts: receipts));
    } catch (_) {
      emit(
        ReceiptsState(
          receipts: state.receipts,
          errorMessage: 'Unable to sync receipts right now.',
        ),
      );
    }
  }
}
