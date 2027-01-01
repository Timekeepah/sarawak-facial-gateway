import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores the persisted Supabase auth session in encrypted device storage
/// (Android Keystore via `flutter_secure_storage`) rather than plain
/// `SharedPreferences`.
class SecureSupabaseLocalStorage extends LocalStorage {
  const SecureSupabaseLocalStorage({
    FlutterSecureStorage? storage,
    this.storageKey = defaultStorageKey,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const String defaultStorageKey = 'sfg_supabase_session';

  final FlutterSecureStorage _storage;
  final String storageKey;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async {
    final value = await _storage.read(key: storageKey);
    return value != null && value.isNotEmpty;
  }

  @override
  Future<String?> accessToken() => _storage.read(key: storageKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: storageKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: storageKey);
}
