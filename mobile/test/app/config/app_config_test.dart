import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/app/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('defaults from environment are empty and unconfigured', () {
      final config = AppConfig.fromEnvironment();
      expect(config.supabaseUrl, isEmpty);
      expect(config.supabasePublishableKey, isEmpty);
      expect(config.faceApiBaseUrl, isEmpty);
      expect(config.environment, 'development');
      expect(config.hasSupabaseConfig, isFalse);
      expect(config.hasFaceApiConfig, isFalse);
    });

    test('validates Supabase URL scheme, host, and publishable key', () {
      const valid = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'public-demo-key',
        faceApiBaseUrl: 'https://face.example.invalid',
        environment: 'staging',
      );
      expect(valid.hasSupabaseConfig, isTrue);
      expect(valid.hasFaceApiConfig, isTrue);

      const missingHost = AppConfig(
        supabaseUrl: 'https://',
        supabasePublishableKey: 'public-demo-key',
        faceApiBaseUrl: 'not-a-url',
        environment: 'staging',
      );
      expect(missingHost.hasSupabaseConfig, isFalse);
      expect(missingHost.hasFaceApiConfig, isFalse);

      const wrongScheme = AppConfig(
        supabaseUrl: 'ftp://example.supabase.co',
        supabasePublishableKey: 'public-demo-key',
        faceApiBaseUrl: 'ftp://face.example.invalid',
        environment: 'staging',
      );
      expect(wrongScheme.hasSupabaseConfig, isFalse);
      expect(wrongScheme.hasFaceApiConfig, isFalse);

      const blankKey = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: '   ',
        faceApiBaseUrl: '',
        environment: 'staging',
      );
      expect(blankKey.hasSupabaseConfig, isFalse);
      expect(blankKey.hasFaceApiConfig, isFalse);
    });

    test('toString never exposes the Supabase publishable key', () {
      const secretMarker = 'never-leak-this-public-key-marker';
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: secretMarker,
        faceApiBaseUrl: 'https://face.example.invalid',
        environment: 'development',
      );
      expect(config.toString(), isNot(contains(secretMarker)));
      expect(config.toString(), contains('hasSupabaseConfig: true'));
      expect(config.toString(), contains('hasFaceApiConfig: true'));
    });
  });
}
