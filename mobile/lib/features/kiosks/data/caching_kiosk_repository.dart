import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class KioskRemoteDataSource {
  Future<List<KioskLocation>> fetchKiosks();
}

/// Calls `sfg_list_kiosks()` on Supabase (returns only kiosks with coordinates).
class SupabaseKioskRemoteDataSource implements KioskRemoteDataSource {
  SupabaseKioskRemoteDataSource({required this._client});

  final SupabaseClient _client;

  @override
  Future<List<KioskLocation>> fetchKiosks() async {
    final result = await _client.rpc<List<Object?>>('sfg_list_kiosks');
    return result
        .whereType<Map<Object?, Object?>>()
        .map((raw) {
          final map = raw.map((k, v) => MapEntry(k.toString(), v));
          return KioskLocation.fromDbRow(map);
        })
        .toList(growable: false);
  }
}

/// SQLite-cached [KioskRepository] backed by `kiosks_cache` in `sfg_receipts.db`.
class CachingKioskRepository implements KioskRepository {
  CachingKioskRepository({
    required this._remoteDataSource,
    required this._localDb,
  });

  final KioskRemoteDataSource _remoteDataSource;
  final SfgLocalDb _localDb;

  @override
  Future<List<KioskLocation>> listKiosks() async {
    try {
      final remote = await _remoteDataSource.fetchKiosks();
      await _localDb.replaceKiosks(
        remote.map((kiosk) => kiosk.toDbRow()).toList(growable: false),
      );
      return remote;
    } catch (_) {
      final cached = await _localDb.getCachedKiosks();
      return cached.map(KioskLocation.fromDbRow).toList(growable: false);
    }
  }

  @override
  Future<KioskLocation?> getKioskById(String id) async {
    final kiosks = await listKiosks();
    for (final kiosk in kiosks) {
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
    final active = (await listKiosks()).where((k) => k.isActive).toList();
    if (active.isEmpty) {
      return null;
    }
    final sorted =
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
    return sorted.first;
  }
}
