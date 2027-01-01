/// Compile-time configuration loaded strictly from `--dart-define`.
///
/// No secrets, URLs, or personal values are ever committed in source files.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.environment,
  });

  /// Reads configuration from compile-time `--dart-define` values.
  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabaseAnonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
      environment: String.fromEnvironment(
        'APP_ENV',
        defaultValue: 'development',
      ),
    );
  }

  /// Supabase project base URL (`--dart-define=SUPABASE_URL=...`).
  final String supabaseUrl;

  /// Supabase public anon/publishable key (`--dart-define=SUPABASE_ANON_KEY=...`).
  final String supabaseAnonKey;

  /// Runtime environment label (`--dart-define=APP_ENV=...`).
  final String environment;

  /// Returns `true` only when a valid HTTP(S) URL and non-empty public key are provided.
  bool get hasSupabaseConfig {
    final uri = Uri.tryParse(supabaseUrl.trim());
    final hasValidUrl =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    return hasValidUrl && supabaseAnonKey.trim().isNotEmpty;
  }

  @override
  String toString() {
    return 'AppConfig(environment: $environment, hasSupabaseConfig: $hasSupabaseConfig)';
  }
}
