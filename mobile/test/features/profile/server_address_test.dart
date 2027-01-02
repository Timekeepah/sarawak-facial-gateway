import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/presentation/profile_screen.dart';

void main() {
  group('FaceApiEndpointResolver', () {
    test('falls back to build default when no override is stored', () async {
      final store = InMemoryServerAddressStore();
      final resolver = FaceApiEndpointResolver(
        store: store,
        defaultBaseUrl: 'https://default.example.com/',
      );

      expect(await resolver.resolve(), 'https://default.example.com');
    });

    test(
      'validates, normalizes, persists, and resets approved HTTPS override URL',
      () async {
        final store = InMemoryServerAddressStore();
        final resolver = FaceApiEndpointResolver(
          store: store,
          defaultBaseUrl: 'https://default.example.com',
          allowedOverrideHosts: const {'demo.example.app'},
          allowOverride: true,
        );

        await expectLater(
          () => resolver.saveOverride('ftp://invalid.example.com'),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          () => resolver.saveOverride('http://demo.example.app'),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          () => resolver.saveOverride('https://evil.example.net'),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          () => resolver.saveOverride('   '),
          throwsA(isA<ArgumentError>()),
        );
        await expectLater(
          () => resolver.saveOverride('no-scheme.example.com'),
          throwsA(isA<ArgumentError>()),
        );

        final saved = await resolver.saveOverride(
          'https://demo.example.app///',
        );
        expect(saved, 'https://demo.example.app');
        expect(await store.readOverride(), 'https://demo.example.app');
        expect(await resolver.resolve(), 'https://demo.example.app');

        await resolver.resetToDefault();
        expect(await store.readOverride(), isNull);
        expect(await resolver.resolve(), 'https://default.example.com');
      },
    );

    test('ignores stored overrides when allowOverride is false', () async {
      final store = InMemoryServerAddressStore(
        initialOverride: 'https://demo.example.app',
      );
      final resolver = FaceApiEndpointResolver(
        store: store,
        defaultBaseUrl: 'https://default.example.com',
        allowedOverrideHosts: const {'demo.example.app'},
        allowOverride: false,
      );

      expect(await resolver.resolve(), 'https://default.example.com');
      await expectLater(
        () => resolver.saveOverride('https://demo.example.app'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  testWidgets(
    'long-pressing version label opens Server address dialog to save and reset',
    (tester) async {
      final store = InMemoryServerAddressStore();
      const config = AppConfig(
        supabaseUrl: '',
        supabasePublishableKey: '',
        faceApiBaseUrl: 'https://build-default.example.com',
        faceApiAllowedHosts: 'demo.ngrok-free.app',
        environment: 'test',
      );
      final authRepo = FakeAuthRepository();
      final authBloc = AuthBloc(authRepository: authRepo);
      final profileCubit = ProfileCubit(
        profileRepository: FakeProfileRepository(),
      );
      addTearDown(() {
        profileCubit.close();
        authBloc.close();
        authRepo.dispose();
      });
      await profileCubit.loadProfile();

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<AppConfig>.value(value: config),
            RepositoryProvider<ServerAddressStore>.value(value: store),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider<AuthBloc>.value(value: authBloc),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ProfileScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final versionFinder = find.byKey(const Key('profile_version_label'));
      await tester.scrollUntilVisible(versionFinder, 200);
      await tester.ensureVisible(versionFinder);
      await tester.pumpAndSettle();
      await tester.longPress(versionFinder);
      await tester.pumpAndSettle();

      expect(find.text('Server address'), findsOneWidget);
      expect(
        find.text('Build default: https://build-default.example.com'),
        findsOneWidget,
      );

      // Invalid URL stays in dialog and shows inline validation error.
      await tester.enterText(
        find.byKey(const Key('server_address_field')),
        'not-a-url',
      );
      await tester.tap(find.byKey(const Key('server_address_save_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter an approved https:// server address.'),
        findsOneWidget,
      );
      expect(await store.readOverride(), isNull);

      // Unapproved host is rejected too.
      await tester.enterText(
        find.byKey(const Key('server_address_field')),
        'https://unapproved.example.org',
      );
      await tester.tap(find.byKey(const Key('server_address_save_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter an approved https:// server address.'),
        findsOneWidget,
      );
      expect(await store.readOverride(), isNull);

      // Valid allowlisted HTTPS URL is normalized and persisted.
      await tester.enterText(
        find.byKey(const Key('server_address_field')),
        'https://demo.ngrok-free.app/',
      );
      await tester.tap(find.byKey(const Key('server_address_save_button')));
      await tester.pumpAndSettle();
      expect(await store.readOverride(), 'https://demo.ngrok-free.app');

      // Reopen dialog and reset back to build default.
      await tester.longPress(versionFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('server_address_reset_button')));
      await tester.pumpAndSettle();
      expect(await store.readOverride(), isNull);
    },
  );
}
