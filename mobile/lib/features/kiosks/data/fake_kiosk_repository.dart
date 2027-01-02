import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

/// Synthetic Sarawak demo kiosks with Haversine distance calculation.
class FakeKioskRepository implements KioskRepository {
  FakeKioskRepository({List<KioskLocation>? kiosks})
    : _kiosks = kiosks ?? _demoKiosks;

  static const List<KioskLocation> _demoKiosks = [
    KioskLocation(
      id: 'kiosk-sbu-01',
      name: 'Demo Market Square Kiosk',
      merchantName: 'Market Square Merchant',
      area: 'Sibu',
      latitude: 2.2873,
      longitude: 111.8305,
      isActive: true,
    ),
    KioskLocation(
      id: 'kiosk-kch-02',
      name: 'Demo Samarahan Hub Kiosk',
      merchantName: 'Samarahan Hub',
      area: 'Kota Samarahan',
      latitude: 1.4648,
      longitude: 110.4272,
      isActive: true,
    ),
    KioskLocation(
      id: 'SFG-KIOSK-001',
      name: 'Demo Waterfront Kiosk',
      merchantName: 'Waterfront Merchant',
      area: 'Kuching Central',
      latitude: 1.5588,
      longitude: 110.3446,
      isActive: true,
    ),
  ];

  final List<KioskLocation> _kiosks;

  @override
  Future<List<KioskLocation>> listKiosks() async =>
      List<KioskLocation>.unmodifiable(_kiosks);

  @override
  Future<KioskLocation?> getKioskById(String id) async {
    for (final kiosk in _kiosks) {
      if (kiosk.id == id) {
        return kiosk;
      }
    }
    return null;
  }

  @override
  Future<KioskLocation?> findNearest({
    required double latitude,
    required double longitude,
  }) async {
    final active = _kiosks.where((kiosk) => kiosk.isActive).toList();
    if (active.isEmpty) {
      return null;
    }

    final withDistances =
        active
            .map(
              (kiosk) => kiosk.copyWith(
                distanceKm: KioskLocation.haversineKm(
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
}
