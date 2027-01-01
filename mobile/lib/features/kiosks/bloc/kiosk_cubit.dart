import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

class KioskState extends Equatable {
  const KioskState({
    this.isLoading = false,
    this.kiosks = const [],
    this.nearest,
    this.errorMessage,
  });

  final bool isLoading;
  final List<KioskLocation> kiosks;
  final KioskLocation? nearest;
  final String? errorMessage;

  @override
  List<Object?> get props => [isLoading, kiosks, nearest, errorMessage];
}

class KioskCubit extends Cubit<KioskState> {
  KioskCubit({required this._kioskRepository}) : super(const KioskState());

  final KioskRepository _kioskRepository;

  /// Placeholder reference coordinate (Kuching city center) until GPS is wired.
  static const double _placeholderLat = 1.5533;
  static const double _placeholderLng = 110.3592;

  Future<void> loadKiosks({double? latitude, double? longitude}) async {
    emit(const KioskState(isLoading: true));
    try {
      final kiosks = await _kioskRepository.listKiosks();
      final nearest = await _kioskRepository.findNearest(
        latitude: latitude ?? _placeholderLat,
        longitude: longitude ?? _placeholderLng,
      );
      emit(KioskState(kiosks: kiosks, nearest: nearest));
    } catch (_) {
      emit(const KioskState(errorMessage: 'Unable to load kiosk locations.'));
    }
  }
}
