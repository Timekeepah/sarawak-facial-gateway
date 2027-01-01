import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/app/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('defaults from environment are empty and unconfigured', () {
      final config = AppConfig.fromEnvironment();
      expect(config.supabaseUrl, isEmpty);
      expect(config.supabaseAnonKey, isEmpty);
      expect(config.environment, 'development');
      expect(config.hasSupabaseConfig, isFalse);
    });

    test('validates Supabase URL scheme, host, and non-empty key', () {
      const valid = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'public-demo-key',
        environment: 'staging',
      );
      expect(valid.hasSupabaseConfig, isTrue);

      const missingHost = AppConfig(
        supabaseUrl: 'https://',
        supabaseAnonKey: 'public-demo-key',
        environment: 'staging',
      );
      expect(missingHost.hasSupabaseConfig, isFalse);

      const wrongScheme = AppConfig(
        supabaseUrl: 'ftp://example.supabase.co',
        supabaseAnonKey: 'public-demo-key',
        environment: 'staging',
      );
      expect(wrongScheme.hasSupabaseConfig, isFalse);

      const blankKey = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: '   ',
        environment: 'staging',
      );
      expect(blankKey.hasSupabaseConfig, isFalse);
    });

    test('toString never exposes the Supabase key', () {
      const secretMarker = 'never-leak-this-public-key-marker';
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: secretMarker,
        environment: 'development',
      );
      expect(config.toString(), isNot(contains(secretMarker)));
      expect(config.toString(), contains('hasSupabaseConfig: true'));
    });
  });
}
