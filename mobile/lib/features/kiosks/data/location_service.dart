import 'package:equatable/equatable.dart';
import 'package:geolocator/geolocator.dart';

enum LocationLookupStatus { available, serviceDisabled, permissionDenied }

class LocationLookupResult extends Equatable {
  const LocationLookupResult({
    required this.status,
    this.latitude,
    this.longitude,
  });

  final LocationLookupStatus status;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates =>
      status == LocationLookupStatus.available &&
      latitude != null &&
      longitude != null;

  @override
  List<Object?> get props => [status, latitude, longitude];
}

abstract interface class LocationService {
  Future<LocationLookupResult> getCurrentLocation();
  Future<void> openLocationSettings();
}

/// Live GPS lookup backed by `package:geolocator`.
class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationLookupResult> getCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const LocationLookupResult(
          status: LocationLookupStatus.serviceDisabled,
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationLookupResult(
          status: LocationLookupStatus.permissionDenied,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LocationLookupResult(
        status: LocationLookupStatus.available,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      return const LocationLookupResult(
        status: LocationLookupStatus.serviceDisabled,
      );
    }
  }

  @override
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }
}

/// Deterministic fake GPS provider for demos and tests.
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.result = const LocationLookupResult(
      status: LocationLookupStatus.serviceDisabled,
    ),
  });

  LocationLookupResult result;

  @override
  Future<LocationLookupResult> getCurrentLocation() async => result;

  @override
  Future<void> openLocationSettings() async {}
}
