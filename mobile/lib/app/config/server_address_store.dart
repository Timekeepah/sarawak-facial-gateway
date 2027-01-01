import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sfg_mobile/app/config/app_config.dart';

/// Persistence layer for the hidden Profile "Server address" override
/// described in `CONTRACT.md` section 6.5.
abstract interface class ServerAddressStore {
  Future<String?> readOverride();
  Future<void> writeOverride(String url);
  Future<void> clearOverride();
}

/// Secure-storage implementation backed by Android Keystore via
/// `flutter_secure_storage`.
class SecureServerAddressStore implements ServerAddressStore {
  SecureServerAddressStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String storageKey = 'sfg_face_api_base_url_override';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readOverride() => _storage.read(key: storageKey);

  @override
  Future<void> writeOverride(String url) =>
      _storage.write(key: storageKey, value: url);

  @override
  Future<void> clearOverride() => _storage.delete(key: storageKey);
}

/// In-memory implementation for fakes and tests.
class InMemoryServerAddressStore implements ServerAddressStore {
  InMemoryServerAddressStore({String? initialOverride})
    : _override = initialOverride;

  String? _override;

  @override
  Future<String?> readOverride() async => _override;

  @override
  Future<void> writeOverride(String url) async {
    _override = url;
  }

  @override
  Future<void> clearOverride() async {
    _override = null;
  }
}

/// Resolves the active face service base URL from secure storage override,
/// falling back to the compile-time `--dart-define=FACE_API_BASE_URL` value.
class FaceApiEndpointResolver {
  FaceApiEndpointResolver({
    required this._store,
    required this._defaultBaseUrl,
  });

  final ServerAddressStore _store;
  final String _defaultBaseUrl;

  String get defaultBaseUrl => _normalize(_defaultBaseUrl);

  static String _normalize(String raw) {
    final trimmed = raw.trim();
    return trimmed.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Returns the normalized override if valid, otherwise the build default.
  Future<String> resolve() async {
    final stored = await _store.readOverride();
    if (stored != null) {
      final normalized = _normalize(stored);
      if (AppConfig.isValidHttpUrl(normalized)) {
        return normalized;
      }
    }
    return defaultBaseUrl;
  }

  /// Validates and persists a new face service override URL.
  Future<String> saveOverride(String rawUrl) async {
    final normalized = _normalize(rawUrl);
    if (!AppConfig.isValidHttpUrl(normalized)) {
      throw ArgumentError('Enter a valid http:// or https:// address.');
    }
    await _store.writeOverride(normalized);
    return normalized;
  }

  /// Removes any saved override so requests fall back to the build default.
  Future<void> resetToDefault() => _store.clearOverride();
}
