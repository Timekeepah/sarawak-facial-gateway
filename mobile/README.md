# SFG Mobile (`my.sfg.sfg_mobile`)

Flutter mobile client for Sarawak Facial Gateway on branch `mad/mobile` (branched from `main_MAD`), built to `docs/mad/CONTRACT.md` (on `mad/contract-db`).

## Structure

```text
mobile/
├── assets/videos/sfg_help_guide.mp4  # Bundled 35s help clip (F8)
├── .env.example                      # Names only (never commit real values)
├── lib/
│   ├── main.dart                     # Loads --dart-define config; picks live vs fake root
│   ├── app/
│   │   ├── app.dart                  # MultiRepositoryProvider + MultiBlocProvider + poller lifecycle
│   │   ├── app_dependencies.dart     # AppDependencies.fake and AppDependencies.live
│   │   ├── config/
│   │   │   ├── app_config.dart       # SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, FACE_API_BASE_URL, APP_ENV
│   │   │   └── server_address_store.dart # Secure-storage override for the face service URL
│   │   ├── router/                   # GoRouter account-state guard & bottom navigation shell
│   │   └── theme/                    # AppColors, AppTokens (ThemeExtension), AppTheme
│   ├── core/
│   │   ├── models/app_failure.dart
│   │   ├── storage/sfg_local_db.dart # SQLite cache (sfg_receipts.db) strictly scoped by user_id
│   │   └── widgets/                  # Brand mark, map card, shared UI pieces
│   └── features/
│       ├── auth/                     # Splash, welcome, login, register, resume, PIN, review, suspended
│       ├── face_scan/                # Consent, front camera oval guide, 3 poses, /biometric/* client
│       ├── dashboard/                # Reactive BLoC wallet balance, recent activity, top-up sheet
│       ├── kiosks/                   # GPS nearest sort, search filter, in-app map & detail
│       ├── receipts/                 # Online load, SQLite offline cache + banner, map pin detail
│       ├── profile/                  # Name edit, camera/gallery avatar, Data & storage, Change PIN, server address dialog
│       ├── notifications/            # Foreground transaction poller & local Android notifications
│       └── help/                     # Bundled help video player with progress bar & play/pause
└── test/                             # Unit & widget tests per feature + 360/600 dp overflow sweep
```

## Feature & Test Map

| ID | Feature | Test file(s) |
|---|---|---|
| F1 | Register, login, session restore, wrong-password copy, resume | `test/features/auth/auth_flow_test.dart` |
| F2 | Face scan consent, 3 poses, <= 400 KB upright JPEG, `/biometric/*`, refusal handling, cancel on back, PIN, activation | `test/features/face_scan/*`, `test/features/auth/auth_flow_test.dart` |
| F3 | BLoC dashboard & reactive top-up | `test/features/dashboard/dashboard_bloc_test.dart`, `test/features/dashboard/dashboard_topup_test.dart` |
| F4 | GPS nearest kiosk list, search filter, map detail | `test/features/kiosks/kiosks_feature_test.dart` |
| F5 | Receipts SQLite offline cache, per-user isolation, offline banner, map pin | `test/features/receipts/receipts_cache_test.dart` |
| F6 | Profile edit, 512px JPEG avatar upload, Data & storage, Change PIN | `test/features/profile/profile_feature_test.dart` |
| F7 | Foreground transaction notifications (20s poll + resume) | `test/features/notifications/notifications_poller_test.dart` |
| F8 | Bundled help video player (play, pause, progress bar) | `test/features/help/help_video_screen_test.dart` |
| §6.5 | Hidden Server address override (secure storage) | `test/features/profile/server_address_test.dart` |
| Layout | Zero-overflow sweep at 360×800 and 600×900 | `test/app/responsive_layout_test.dart` |
| Nav | End-to-end route/tab/logout navigation | `test/app/app_navigation_test.dart` |

## Prerequisites

- Flutter stable (`3.50.0` / Dart `3.14.0` verified here; compatible with `3.50.1` via `package:material_ui/material_ui.dart`)
- Android SDK (`platforms;android-37.0` / `build-tools;36.0.0`, OpenJDK 17 or 21)
- Accepted Android SDK licenses

In the remote dev VM, run `/home/antigravity/env-setup.sh` to verify or idempotently configure the toolchain.

## Environment Settings (`--dart-define`)

Never commit real Supabase URLs, keys, passwords, or `.env` files to Git. See `mobile/.env.example` for the exact variable names:

- `SUPABASE_URL` — Supabase project base URL
- `SUPABASE_PUBLISHABLE_KEY` — public publishable key
- `FACE_API_BASE_URL` — trusted face service base URL (HTTPS on port 443)
- `FACE_API_ALLOWED_HOSTS` — optional comma-separated allowlisted hostnames for debug-only face service overrides
- `APP_ENV` — environment label (defaults to `development`)

When `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are omitted (or invalid), `main.dart` boots `AppDependencies.fake` so tests and UI previews run offline with synthetic data. When valid values are supplied, `main.dart` calls `Supabase.initialize` and boots `AppDependencies.live`.

### Hidden "Server address" override (debug builds only)

Release builds always use the compile-time `FACE_API_BASE_URL` and hide the override dialog. In debug builds only, to point at another approved face service host without rebuilding:

1. Open the **Profile** tab.
2. **Long-press** the version label (`SFG Mobile v1.0.0`) at the bottom.
3. Enter an **`https://` URL on the default port (443)** whose host is in `FACE_API_ALLOWED_HOSTS` (or matches `FACE_API_BASE_URL`), then tap **Save** (stored in Android Keystore via `flutter_secure_storage`). Plain `http://`, userinfo, custom ports, unapproved hosts, and redirects are rejected. Tap **Reset** to return to the build-time `FACE_API_BASE_URL`.

## Commands

Run from `mobile/`:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64,android-x64
flutter build apk --release --split-per-abi
```

Include `android-x64` when building APKs for desktop Android emulators so `x86_64` libraries are bundled alongside `arm64-v8a`.

Build with live `--dart-define` settings:

```bash
flutter build apk --release --split-per-abi \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLIC_PUBLISHABLE_KEY \
  --dart-define=FACE_API_BASE_URL=https://YOUR_FACE_SERVICE_HOST \
  --dart-define=APP_ENV=production
```

Output APKs:

```text
mobile/build/app/outputs/flutter-apk/app-debug.apk
mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
mobile/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
mobile/build/app/outputs/flutter-apk/app-x86_64-release.apk
```

## Notes

- Styled to the shared SFG design guide (`Inter` bundled locally under `assets/fonts/`, WCAG AA 4.5:1 colour pairs in `lib/app/theme/`, bottom bar below 600 dp, labelled `NavigationRail` from 600 dp).
- Kiosk locator shows every kiosk with coordinates returned by `sfg_list_kiosks()`; only `SFG-KIOSK-001` can process real kiosk payments because the face service accepts only its own `kiosk.key`.
- Database additions (`mad_001`–`mad_004` on `mad/contract-db`) are not yet applied live; tests verify every contract path via fakes, `MockClient`, and `sqflite_common_ffi`.
