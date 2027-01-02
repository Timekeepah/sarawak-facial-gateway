import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';

class KioskState extends Equatable {
  const KioskState({
    this.isLoading = false,
    this.kiosks = const [],
    this.nearest,
    this.locationAvailable = false,
    this.userLatitude,
    this.userLongitude,
    this.locationHint,
    this.searchQuery = '',
    this.errorMessage,
  });

  final bool isLoading;
  final List<KioskLocation> kiosks;
  final KioskLocation? nearest;
  final bool locationAvailable;
  final double? userLatitude;
  final double? userLongitude;
  final String? locationHint;
  final String searchQuery;
  final String? errorMessage;

  List<KioskLocation> get filteredKiosks {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return kiosks;
    }
    return kiosks
        .where((kiosk) {
          return kiosk.name.toLowerCase().contains(query) ||
              kiosk.merchantName.toLowerCase().contains(query) ||
              kiosk.area.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  KioskState copyWith({
    bool? isLoading,
    List<KioskLocation>? kiosks,
    KioskLocation? nearest,
    bool clearNearest = false,
    bool? locationAvailable,
    double? userLatitude,
    double? userLongitude,
    bool clearUserLocation = false,
    String? locationHint,
    bool clearHint = false,
    String? searchQuery,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KioskState(
      isLoading: isLoading ?? this.isLoading,
      kiosks: kiosks ?? this.kiosks,
      nearest: clearNearest ? null : (nearest ?? this.nearest),
      locationAvailable: locationAvailable ?? this.locationAvailable,
      userLatitude: clearUserLocation
          ? null
          : (userLatitude ?? this.userLatitude),
      userLongitude: clearUserLocation
          ? null
          : (userLongitude ?? this.userLongitude),
      locationHint: clearHint ? null : (locationHint ?? this.locationHint),
      searchQuery: searchQuery ?? this.searchQuery,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    kiosks,
    nearest,
    locationAvailable,
    userLatitude,
    userLongitude,
    locationHint,
    searchQuery,
    errorMessage,
  ];
}

class KioskCubit extends Cubit<KioskState> {
  KioskCubit({required this._kioskRepository, LocationService? locationService})
    : _locationService = locationService ?? FakeLocationService(),
      super(const KioskState());

  final KioskRepository _kioskRepository;
  final LocationService _locationService;
  int _loadGeneration = 0;

  Future<void> loadKiosks({double? latitude, double? longitude}) async {
    final gen = ++_loadGeneration;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final rawKiosks = await _kioskRepository.listKiosks();
      if (isClosed || gen != _loadGeneration) {
        return;
      }
      double? lat = latitude;
      double? lng = longitude;
      String? hint;

      if (lat == null || lng == null) {
        final lookup = await _locationService.getCurrentLocation();
        if (isClosed || gen != _loadGeneration) {
          return;
        }
        if (lookup.hasCoordinates) {
          lat = lookup.latitude;
          lng = lookup.longitude;
        } else {
          hint = lookup.status == LocationLookupStatus.permissionDenied
              ? 'Location permission is denied. Showing kiosks unsorted.'
              : 'Turn on location to sort kiosks by distance.';
        }
      }

      if (isClosed || gen != _loadGeneration) {
        return;
      }
      if (lat != null && lng != null) {
        final sorted =
            rawKiosks
                .map(
                  (kiosk) => kiosk.copyWith(
                    distanceKm: KioskLocation.haversineKm(
                      lat!,
                      lng!,
                      kiosk.latitude,
                      kiosk.longitude,
                    ),
                  ),
                )
                .toList()
              ..sort(
                (a, b) => (a.distanceKm ?? double.infinity).compareTo(
                  b.distanceKm ?? double.infinity,
                ),
              );
        final nearest = sorted.where((k) => k.isActive).firstOrNull;
        emit(
          state.copyWith(
            isLoading: false,
            kiosks: sorted,
            nearest: nearest,
            clearNearest: nearest == null,
            locationAvailable: true,
            userLatitude: lat,
            userLongitude: lng,
            clearHint: true,
          ),
        );
      } else {
        emit(
          state.copyWith(
            isLoading: false,
            kiosks: rawKiosks,
            clearNearest: true,
            locationAvailable: false,
            clearUserLocation: true,
            locationHint: hint,
          ),
        );
      }
    } catch (_) {
      if (isClosed || gen != _loadGeneration) {
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Unable to load kiosk locations.',
        ),
      );
    }
  }

  void updateSearch(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  Future<void> openLocationSettings() =>
      _locationService.openLocationSettings();
}
