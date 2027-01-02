import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class ReceiptsState extends Equatable {
  const ReceiptsState({
    this.isLoading = false,
    this.isOffline = false,
    this.selectedType = 'all',
    this.receipts = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final bool isOffline;
  final String selectedType;
  final List<ReceiptRecord> receipts;
  final String? errorMessage;

  List<ReceiptRecord> get filteredReceipts {
    if (selectedType == 'all') {
      return receipts;
    }
    return receipts
        .where((receipt) => receipt.type == selectedType)
        .toList(growable: false);
  }

  ReceiptsState copyWith({
    bool? isLoading,
    bool? isOffline,
    String? selectedType,
    List<ReceiptRecord>? receipts,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ReceiptsState(
      isLoading: isLoading ?? this.isLoading,
      isOffline: isOffline ?? this.isOffline,
      selectedType: selectedType ?? this.selectedType,
      receipts: receipts ?? this.receipts,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    isOffline,
    selectedType,
    receipts,
    errorMessage,
  ];
}

class ReceiptsCubit extends Cubit<ReceiptsState> {
  ReceiptsCubit({required this._receiptRepository})
    : super(const ReceiptsState());

  final ReceiptRepository _receiptRepository;
  int _generation = 0;

  Future<void> loadReceipts({String? userId}) async {
    final gen = ++_generation;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _receiptRepository.loadReceipts(userId: userId);
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          isOffline: result.isOffline,
          receipts: result.receipts,
          clearError: true,
        ),
      );
    } catch (_) {
      if (isClosed || gen != _generation) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Unable to load receipts.',
        ),
      );
    }
  }

  void setFilter(String type) {
    emit(state.copyWith(selectedType: type));
  }

  Future<void> syncReceipts({String? userId}) => loadReceipts(userId: userId);

  void clear() {
    _generation++;
    emit(const ReceiptsState());
  }
}
