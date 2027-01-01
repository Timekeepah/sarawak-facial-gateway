import 'dart:math' as math;

import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

/// Synthetic Sarawak demo kiosks with Haversine distance calculation.
class FakeKioskRepository implements KioskRepository {
  static const List<KioskLocation> _demoKiosks = [
    KioskLocation(
      id: 'kiosk-kch-01',
      name: 'Demo Waterfront Kiosk',
      area: 'Kuching Central',
      latitude: 1.5588,
      longitude: 110.3446,
      isActive: true,
    ),
    KioskLocation(
      id: 'kiosk-kch-02',
      name: 'Demo Samarahan Hub Kiosk',
      area: 'Kota Samarahan',
      latitude: 1.4648,
      longitude: 110.4272,
      isActive: true,
    ),
    KioskLocation(
      id: 'kiosk-sbu-01',
      name: 'Demo Market Square Kiosk',
      area: 'Sibu',
      latitude: 2.2873,
      longitude: 111.8305,
      isActive: false,
    ),
  ];

  @override
  Future<List<KioskLocation>> listKiosks() async => _demoKiosks;

  @override
  Future<KioskLocation?> findNearest({
    required double latitude,
    required double longitude,
  }) async {
    final active = _demoKiosks.where((kiosk) => kiosk.isActive).toList();
    if (active.isEmpty) {
      return null;
    }

    final withDistances =
        active
            .map(
              (kiosk) => kiosk.copyWith(
                distanceKm: _distanceKm(
                  latitude,
                  longitude,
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
    return withDistances.first;
  }

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double degrees) => degrees * (math.pi / 180);
}
