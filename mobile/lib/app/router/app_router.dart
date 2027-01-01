import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/router/app_shell.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/presentation/login_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/register_screen.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosks_screen.dart';
import 'package:sfg_mobile/features/notifications/presentation/notifications_screen.dart';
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

/// Manages [GoRouter] and its auth-stream refresh listener lifecycle.
class AppRouter {
  AppRouter({required AuthBloc authBloc})
    : _refreshListenable = _GoRouterRefreshStream(authBloc.stream) {
    router = GoRouter(
      initialLocation: '/login',
      refreshListenable: _refreshListenable,
      redirect: (context, state) {
        final isAuthenticated = authBloc.state.isAuthenticated;
        final location = state.matchedLocation;
        final isAuthRoute = location == '/login' || location == '/register';

        if (!isAuthenticated && !isAuthRoute) {
          return '/login';
        }
        if (isAuthenticated && isAuthRoute) {
          return '/dashboard';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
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
                  builder: (context, state) => const KiosksScreen(),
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
                  builder: (context, state) => const ProfileScreen(),
                ),
              ],
            ),
          ],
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
