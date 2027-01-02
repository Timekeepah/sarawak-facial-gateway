import 'package:flutter/foundation.dart';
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
///
/// In release builds ([allowOverride] == `false`), overrides are ignored so
/// biometric traffic only goes to the built-in origin. In debug builds,
/// overrides must use `https://`, contain no userInfo, and match either the
/// built-in origin host or [allowedOverrideHosts].
class FaceApiEndpointResolver {
  FaceApiEndpointResolver({
    required this._store,
    required this._defaultBaseUrl,
    Set<String> allowedOverrideHosts = const <String>{},
    this.allowOverride = !kReleaseMode,
  }) : _allowedOverrideHosts = allowedOverrideHosts
           .map((host) => host.trim().toLowerCase())
           .where((host) => host.isNotEmpty)
           .toSet();

  final ServerAddressStore _store;
  final String _defaultBaseUrl;
  final Set<String> _allowedOverrideHosts;
  final bool allowOverride;

  String get defaultBaseUrl => _normalize(_defaultBaseUrl);

  Set<String> get _effectiveAllowedHosts {
    final hosts = <String>{..._allowedOverrideHosts};
    final normalizedDefault = defaultBaseUrl;
    if (AppConfig.isValidHttpsUrl(normalizedDefault)) {
      final defaultUri = Uri.tryParse(normalizedDefault);
      if (defaultUri != null && defaultUri.host.isNotEmpty) {
        hosts.add(defaultUri.host.toLowerCase());
      }
    }
    return hosts;
  }

  bool _isApprovedOverride(String normalizedUrl) {
    if (!AppConfig.isValidHttpsUrl(normalizedUrl)) {
      return false;
    }
    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null || uri.host.isEmpty) {
      return false;
    }
    return _effectiveAllowedHosts.contains(uri.host.toLowerCase());
  }

  static String _normalize(String raw) {
    final trimmed = raw.trim();
    return trimmed.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Returns the normalized override if allowed and approved, otherwise the build default.
  Future<String> resolve() async {
    if (!allowOverride) {
      return defaultBaseUrl;
    }
    final stored = await _store.readOverride();
    if (stored != null) {
      final normalized = _normalize(stored);
      if (_isApprovedOverride(normalized)) {
        return normalized;
      }
    }
    return defaultBaseUrl;
  }

  /// Validates and persists a new face service override URL.
  Future<String> saveOverride(String rawUrl) async {
    if (!allowOverride) {
      throw ArgumentError(
        'Server address override is disabled in release builds.',
      );
    }
    final normalized = _normalize(rawUrl);
    if (!_isApprovedOverride(normalized)) {
      throw ArgumentError('Enter an approved https:// server address.');
    }
    await _store.writeOverride(normalized);
    return normalized;
  }

  /// Removes any saved override so requests fall back to the build default.
  Future<void> resetToDefault() => _store.clearOverride();
}
