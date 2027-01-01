/// Compile-time configuration loaded strictly from `--dart-define`.
///
/// No secrets, URLs, or personal values are ever committed in source files.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.faceApiBaseUrl,
    required this.environment,
  });

  /// Reads configuration from compile-time `--dart-define` values.
  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      faceApiBaseUrl: String.fromEnvironment('FACE_API_BASE_URL'),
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

  /// Runtime environment label (`--dart-define=APP_ENV=...`).
  final String environment;

  /// Returns `true` only when a valid HTTP(S) URL and non-empty publishable key are provided.
  bool get hasSupabaseConfig {
    return _isValidHttpUrl(supabaseUrl) &&
        supabasePublishableKey.trim().isNotEmpty;
  }

  /// Returns `true` only when a valid HTTP(S) face service URL is provided.
  bool get hasFaceApiConfig => _isValidHttpUrl(faceApiBaseUrl);

  static bool isValidHttpUrl(String value) => _isValidHttpUrl(value);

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
