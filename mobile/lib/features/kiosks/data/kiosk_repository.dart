import 'package:equatable/equatable.dart';

class KioskLocation extends Equatable {
  const KioskLocation({
    required this.id,
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.isActive,
    this.distanceKm,
  });

  final String id;
  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final bool isActive;
  final double? distanceKm;

  KioskLocation copyWith({double? distanceKm}) {
    return KioskLocation(
      id: id,
      name: name,
      area: area,
      latitude: latitude,
      longitude: longitude,
      isActive: isActive,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    area,
    latitude,
    longitude,
    isActive,
    distanceKm,
  ];
}

/// Data-source contract for kiosk lookup and nearest-kiosk GPS resolution.
abstract interface class KioskRepository {
  Future<List<KioskLocation>> listKiosks();

  Future<KioskLocation?> findNearest({
    required double latitude,
    required double longitude,
  });
}
