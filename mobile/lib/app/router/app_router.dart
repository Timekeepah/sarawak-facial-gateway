import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/router/app_shell.dart';
import 'package:sfg_mobile/app/router/door_walk_transition.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/presentation/login_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/register_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/review_activate_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/set_pin_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/splash_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/suspended_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';
import 'package:sfg_mobile/features/help/presentation/help_video_screen.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosk_detail_screen.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosks_screen.dart';
import 'package:sfg_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/change_pin_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/data_storage_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/profile_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipts_screen.dart';

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

/// Manages [GoRouter] and account-state routing per `CONTRACT.md` section 4.
class AppRouter {
  AppRouter({
    required AuthBloc authBloc,
    CameraCaptureController Function()? cameraControllerFactory,
    TileProvider? mapTileProvider,
    VoidCallback? onServerAddressTrigger,
  }) : _refreshListenable = _GoRouterRefreshStream(authBloc.stream) {
    router = GoRouter(
      initialLocation: '/splash',
      refreshListenable: _refreshListenable,
      redirect: (context, state) {
        final authState = authBloc.state;
        final location = state.matchedLocation;

        if (authState.status == AuthStatus.unknown) {
          return location == '/splash' ? null : '/splash';
        }

        final isPublicRoute =
            location == '/welcome' ||
            location == '/login' ||
            location == '/register';

        if (!authState.isAuthenticated) {
          if (location == '/splash') {
            return '/welcome';
          }
          if (!isPublicRoute) {
            return '/login';
          }
          return null;
        }

        final accountState = authState.user!.accountState;
        switch (accountState) {
          case AccountState.pendingFace:
            return location == '/onboarding/face' ? null : '/onboarding/face';
          case AccountState.pendingPin:
            return location == '/onboarding/pin' ? null : '/onboarding/pin';
          case AccountState.pendingReview:
            return location == '/onboarding/review'
                ? null
                : '/onboarding/review';
          case AccountState.suspended:
            return location == '/suspended' ? null : '/suspended';
          case AccountState.active:
            final isOnboardingOrAuth =
                location == '/splash' ||
                isPublicRoute ||
                location.startsWith('/onboarding') ||
                location == '/suspended';
            if (isOnboardingOrAuth) {
              return '/dashboard';
            }
            return null;
        }
      },
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/welcome',
          builder: (context, state) => const WelcomeScreen(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          pageBuilder: (context, state) => buildDoorWalkRegisterPage(
            context: context,
            state: state,
            child: const RegisterScreen(),
          ),
        ),
        GoRoute(
          path: '/onboarding/face',
          builder: (context, state) => FaceScanScreen(
            purpose: BiometricPurpose.enrol,
            cameraControllerFactory: cameraControllerFactory,
            onCompleted: () => authBloc.add(const AuthFaceEnrolmentCompleted()),
            onCancel: () => authBloc.add(const AuthSignOutRequested()),
            onSessionExpired: () => authBloc.add(const AuthSignOutRequested()),
          ),
        ),
        GoRoute(
          path: '/onboarding/pin',
          builder: (context, state) => const SetPinScreen(),
        ),
        GoRoute(
          path: '/onboarding/review',
          builder: (context, state) => const ReviewActivateScreen(),
        ),
        GoRoute(
          path: '/suspended',
          builder: (context, state) => const SuspendedScreen(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return AppShell(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (context, state) => const DashboardScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/kiosks',
                  builder: (context, state) =>
                      KiosksScreen(tileProvider: mapTileProvider),
                  routes: [
                    GoRoute(
                      path: ':id',
                      builder: (context, state) => KioskDetailScreen(
                        kioskId: state.pathParameters['id'] ?? '',
                        tileProvider: mapTileProvider,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/receipts',
                  builder: (context, state) => const ReceiptsScreen(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      builder: (context, state) => ReceiptDetailScreen(
                        receiptId: state.pathParameters['id'] ?? '',
                        tileProvider: mapTileProvider,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (context, state) =>
                      ProfileScreen(onVersionLongPress: onServerAddressTrigger),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/profile/data-storage',
          builder: (context, state) => const DataStorageScreen(),
        ),
        GoRoute(
          path: '/profile/change-pin',
          builder: (context, state) => const ChangePinScreen(),
        ),
        GoRoute(
          path: '/profile/reenrol-face',
          builder: (context, state) => FaceScanScreen(
            purpose: BiometricPurpose.reenrol,
            cameraControllerFactory: cameraControllerFactory,
            onCompleted: () => context.pop(),
            onCancel: () => context.pop(),
            onSessionExpired: () => authBloc.add(const AuthSignOutRequested()),
          ),
        ),
        GoRoute(
          path: '/profile/help',
          builder: (context, state) => const HelpVideoScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
      ],
    );
  }

  final _GoRouterRefreshStream _refreshListenable;
  late final GoRouter router;

  void dispose() {
    router.dispose();
    _refreshListenable.dispose();
  }
}
