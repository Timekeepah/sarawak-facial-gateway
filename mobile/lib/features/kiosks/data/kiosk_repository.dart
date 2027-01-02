import 'dart:math' as math;

import 'package:equatable/equatable.dart';

class KioskLocation extends Equatable {
  const KioskLocation({
    required this.id,
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.isActive,
    this.merchantName = '',
    this.distanceKm,
  });

  factory KioskLocation.fromDbRow(Map<String, Object?> row) {
    final rawActive = row['is_active'];
    final isActive = switch (rawActive) {
      bool value => value,
      num value => value != 0,
      String value => value.toLowerCase() == 'true' || value == '1',
      _ => false,
    };
    return KioskLocation(
      id: row['id'] as String? ?? '',
      name: row['kiosk_name'] as String? ?? '',
      merchantName: row['merchant_name'] as String? ?? '',
      area: row['merchant_location'] as String? ?? '',
      latitude: (row['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (row['longitude'] as num?)?.toDouble() ?? 0,
      isActive: isActive,
    );
  }

  final String id;
  final String name;
  final String merchantName;
  final String area;
  final double latitude;
  final double longitude;
  final bool isActive;
  final double? distanceKm;

  KioskLocation copyWith({double? distanceKm}) {
    return KioskLocation(
      id: id,
      name: name,
      merchantName: merchantName,
      area: area,
      latitude: latitude,
      longitude: longitude,
      isActive: isActive,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }

  Map<String, Object?> toDbRow() {
    return {
      'id': id,
      'kiosk_name': name,
      'merchant_name': merchantName,
      'merchant_location': area,
      'latitude': latitude,
      'longitude': longitude,
      'is_active': isActive ? 1 : 0,
    };
  }

  /// Great-circle Haversine distance in kilometers.
  static double haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat2 - lat1) * (math.pi / 180);
    final dLon = (lon2 - lon1) * (math.pi / 180);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * (math.pi / 180)) *
            math.cos(lat2 * (math.pi / 180)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    merchantName,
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

  Future<KioskLocation?> getKioskById(String id);

  Future<KioskLocation?> findNearest({
    required double latitude,
    required double longitude,
  });
}
