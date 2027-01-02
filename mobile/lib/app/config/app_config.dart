/// Compile-time configuration loaded strictly from `--dart-define`.
///
/// No secrets, URLs, or personal values are ever committed in source files.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.faceApiBaseUrl,
    required this.environment,
    this.faceApiAllowedHosts = '',
  });

  /// Reads configuration from compile-time `--dart-define` values.
  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      faceApiBaseUrl: String.fromEnvironment('FACE_API_BASE_URL'),
      faceApiAllowedHosts: String.fromEnvironment('FACE_API_ALLOWED_HOSTS'),
      environment: String.fromEnvironment(
        'APP_ENV',
        defaultValue: 'development',
      ),
    );
  }

  /// Supabase project base URL (`--dart-define=SUPABASE_URL=...`).
  final String supabaseUrl;

  /// Supabase public publishable key (`--dart-define=SUPABASE_PUBLISHABLE_KEY=...`).
  final String supabasePublishableKey;

  /// Trusted face service base URL (`--dart-define=FACE_API_BASE_URL=...`).
  final String faceApiBaseUrl;

  /// Comma-separated approved hostnames for debug face API overrides
  /// (`--dart-define=FACE_API_ALLOWED_HOSTS=host1,host2`).
  final String faceApiAllowedHosts;

  /// Runtime environment label (`--dart-define=APP_ENV=...`).
  final String environment;

  /// Lowercase allowlisted hostnames for debug-mode face API overrides.
  /// Includes the host of [faceApiBaseUrl] when it is a valid HTTPS URL.
  Set<String> get parsedAllowedFaceHosts {
    final hosts = <String>{};
    for (final raw in faceApiAllowedHosts.split(',')) {
      final host = raw.trim().toLowerCase();
      if (host.isNotEmpty) {
        hosts.add(host);
      }
    }
    if (isValidHttpsUrl(faceApiBaseUrl)) {
      final defaultUri = Uri.tryParse(faceApiBaseUrl.trim());
      if (defaultUri != null && defaultUri.host.isNotEmpty) {
        hosts.add(defaultUri.host.toLowerCase());
      }
    }
    return Set.unmodifiable(hosts);
  }

  /// Returns `true` only when a valid HTTP(S) URL and non-empty publishable key are provided.
  bool get hasSupabaseConfig {
    return _isValidHttpUrl(supabaseUrl) &&
        supabasePublishableKey.trim().isNotEmpty;
  }

  /// Returns `true` only when a valid HTTPS face service URL on port 443 is provided.
  bool get hasFaceApiConfig => isValidHttpsUrl(faceApiBaseUrl);

  static bool isValidHttpUrl(String value) => _isValidHttpUrl(value);

  static bool isValidHttpsUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443);
  }

  static bool _isValidHttpUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  @override
  String toString() {
    return 'AppConfig(environment: $environment, '
        'hasSupabaseConfig: $hasSupabaseConfig, '
        'hasFaceApiConfig: $hasFaceApiConfig)';
  }
}
