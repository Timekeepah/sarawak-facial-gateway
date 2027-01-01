# SFG Mobile (`my.sfg.sfg_mobile`)

Flutter foundation for the Sarawak Facial Gateway mobile app on branch `mad/mobile` (branched from `main_MAD`).

This step establishes the buildable Android APK shell, strict linting, theme tokens aligned with `platform/sfg/web/src/styles/global.css`, declarative routing with `go_router`, `flutter_bloc` state management, and repository interfaces backed by synthetic in-memory data so Supabase and SQLite can swap in cleanly once the shared contract lands.

## Structure

```text
lib/
├── main.dart                     # Loads --dart-define config and boots SfgApp
├── app/
│   ├── app.dart                  # MultiRepositoryProvider + MultiBlocProvider + MaterialApp.router
│   ├── app_dependencies.dart     # Composition root holding abstract repository interfaces
│   ├── config/app_config.dart    # Compile-time --dart-define reader (no committed keys)
│   ├── router/                   # GoRouter auth guard + StatefulShellRoute bottom navigation
│   └── theme/                    # SFG Material 3 theme & web-aligned color tokens
├── core/
│   ├── models/app_failure.dart   # Shared failure type
│   └── widgets/                  # Brand mark & placeholder banners
└── features/
    ├── auth/                     # Sign-in & registration (AuthRepository + AuthBloc)
    ├── dashboard/                # Reactive wallet overview (DashboardRepository + DashboardBloc)
    ├── kiosks/                   # Nearest kiosk by GPS (KioskRepository + KioskCubit)
    ├── profile/                  # Profile & camera/gallery upload (ProfileRepository + ProfileCubit)
    ├── receipts/                 # Offline receipts cache (ReceiptRepository + ReceiptsCubit)
    └── notifications/            # Local/in-app notifications (NotificationRepository + NotificationsCubit)
```

## Prerequisites

- Flutter stable (`3.50.0` / Dart `3.14.0` used here)
- Android SDK (`platforms;android-35` / `build-tools;35.0.0`, OpenJDK 17 or 21)
- Accepted Android SDK licenses

In the remote dev VM, run `/home/antigravity/env-setup.sh` to verify or idempotently configure the toolchain.

## Commands

Run from `mobile/`:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

### Passing Supabase config safely

Never commit Supabase URLs, keys, or `.env` files to Git. Supply compile-time values via `--dart-define`:

```bash
flutter build apk --debug \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_PUBLISHABLE_KEY \
  --dart-define=APP_ENV=development
```

Output APK path:

```text
mobile/build/app/outputs/flutter-apk/app-debug.apk
```

## Current Boundary (Step 1)

- Uses synthetic in-memory repositories only; does **not** connect to the live Supabase database.
- `supabase_flutter` is included so Pub resolution and Android Gradle compatibility are verified early, while native plugins for GPS, camera/gallery, SQLite caching, and local notifications are deferred until the shared contract locks.
