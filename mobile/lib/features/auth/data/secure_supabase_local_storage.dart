import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stores the persisted Supabase auth session in encrypted device storage
/// (Android Keystore via `flutter_secure_storage`) rather than plain
/// `SharedPreferences`.
class SecureSupabaseLocalStorage extends LocalStorage {
  const SecureSupabaseLocalStorage({
    FlutterSecureStorage? storage,
    this.storageKey = defaultStorageKey,
    this.supabaseUrl,
    this._legacyStorage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const String defaultStorageKey = 'sfg_supabase_session';

  final FlutterSecureStorage _storage;
  final String storageKey;
  final String? supabaseUrl;
  final LocalStorage? _legacyStorage;

  /// Derives the legacy `supabase_flutter` `SharedPreferences` key
  /// (`sb-<first-host-label>-auth-token`) from [supabaseUrl] without
  /// hardcoding any project host in source code.
  static String? legacyPersistSessionKeyForUrl(String? supabaseUrl) {
    final trimmed = supabaseUrl?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    final hostPrefix = uri.host.split('.').first.trim();
    if (hostPrefix.isEmpty) {
      return null;
    }
    return 'sb-$hostPrefix-auth-token';
  }

  @override
  Future<void> initialize() async {
    final legacyKey = legacyPersistSessionKeyForUrl(supabaseUrl);
    final legacy =
        _legacyStorage ??
        (legacyKey != null
            ? SharedPreferencesLocalStorage(persistSessionKey: legacyKey)
            : null);
    if (legacy == null) {
      return;
    }
    try {
      await legacy.initialize();
      await legacy.removePersistedSession();
    } catch (_) {
      // Ignore when SharedPreferences plugin is unavailable or key is absent.
    }
  }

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
