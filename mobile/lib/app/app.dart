import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/router/app_router.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';
import 'package:sfg_mobile/features/notifications/data/notification_permission_service.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class SfgApp extends StatefulWidget {
  const SfgApp({
    super.key,
    required this.dependencies,
    this.cameraControllerFactory,
    this.mapTileProvider,
    this.enableNotificationPoller = false,
    this.pollInterval = const Duration(seconds: 20),
  });

  final AppDependencies dependencies;
  final CameraCaptureController Function()? cameraControllerFactory;
  final TileProvider? mapTileProvider;
  final bool enableNotificationPoller;
  final Duration pollInterval;

  @override
  State<SfgApp> createState() => _SfgAppState();
}

class _SfgAppState extends State<SfgApp> with WidgetsBindingObserver {
  late final AuthBloc _authBloc;
  late final DashboardBloc _dashboardBloc;
  late final KioskCubit _kioskCubit;
  late final ProfileCubit _profileCubit;
  late final ReceiptsCubit _receiptsCubit;
  late final NotificationsCubit _notificationsCubit;
  late final AppRouter _appRouter;

  TransactionNotificationPoller? _poller;
  String? _pollerUserId;
  String? _activeContentUserId;
  int _sessionGeneration = 0;
  StreamSubscription<AuthState>? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final deps = widget.dependencies;
    _authBloc = AuthBloc(authRepository: deps.authRepository)
      ..add(const AuthSessionRequested());
    _dashboardBloc = DashboardBloc(
      dashboardRepository: deps.dashboardRepository,
    );
    _kioskCubit = KioskCubit(
      kioskRepository: deps.kioskRepository,
      locationService: deps.locationService,
    )..loadKiosks();
    _profileCubit = ProfileCubit(
      profileRepository: deps.profileRepository,
      mediaPickerService: deps.mediaPickerService,
    );
    _receiptsCubit = ReceiptsCubit(receiptRepository: deps.receiptRepository);
    _notificationsCubit = NotificationsCubit(
      notificationRepository: deps.notificationRepository,
    );
    _appRouter = AppRouter(
      authBloc: _authBloc,
      cameraControllerFactory: widget.cameraControllerFactory,
      mapTileProvider: widget.mapTileProvider,
    );

    if (widget.enableNotificationPoller) {
      unawaited(_safeInitNotifications());
    }
    _authStateSubscription = _authBloc.stream.listen(_onAuthStateChanged);
    _onAuthStateChanged(_authBloc.state);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _authBloc.state.isAuthenticated) {
      _authBloc.add(const AuthProfileRefreshRequested());
    }
  }

  Future<void> _safeInitNotifications() async {
    try {
      await widget.dependencies.localNotificationService.initialize();
    } catch (_) {
      // Keep app running cleanly if notification initialization is unavailable.
    }
  }

  void _onAuthStateChanged(AuthState authState) {
    if (authState.status == AuthStatus.unknown ||
        authState.status == AuthStatus.loading) {
      return;
    }
    final user = authState.user;
    if (authState.status == AuthStatus.authenticated &&
        user != null &&
        user.accountState == AccountState.active) {
      if (_activeContentUserId != user.id) {
        _sessionGeneration++;
        _activeContentUserId = user.id;
        _dashboardBloc.add(const DashboardCleared());
        _receiptsCubit.clear();
        _notificationsCubit.clear();
        _profileCubit.clear();
        _dashboardBloc.add(DashboardSubscriptionRequested(userId: user.id));
        unawaited(_kioskCubit.loadKiosks());
        unawaited(_receiptsCubit.loadReceipts(userId: user.id));
        unawaited(_notificationsCubit.loadNotifications(userId: user.id));
        unawaited(_profileCubit.loadProfile(userId: user.id));
      }
      _startPollerIfEnabled(user.id, _sessionGeneration);
    } else {
      _stopPoller();
      final previousUserId = _activeContentUserId;
      if (!authState.isAuthenticated ||
          user?.accountState == AccountState.suspended) {
        _sessionGeneration++;
        _activeContentUserId = null;
        _dashboardBloc.add(const DashboardCleared());
        _receiptsCubit.clear();
        _notificationsCubit.clear();
        _profileCubit.clear();
        if (!authState.isAuthenticated) {
          unawaited(widget.dependencies.localNotificationService.cancelAll());
          if (previousUserId != null && previousUserId.isNotEmpty) {
            unawaited(
              widget.dependencies.profileRepository.clearLocalDataForUser(
                previousUserId,
              ),
            );
          }
        }
      }
    }
  }

  void _startPollerIfEnabled(String userId, int generation) {
    if (!widget.enableNotificationPoller) {
      return;
    }
    if (_pollerUserId == userId && _poller != null && _poller!.isRunning) {
      return;
    }
    _poller?.stop();
    _pollerUserId = userId;
    final poller = TransactionNotificationPoller(
      receiptRepository: widget.dependencies.receiptRepository,
      notificationService: widget.dependencies.localNotificationService,
      notificationRepository: widget.dependencies.notificationRepository,
      interval: widget.pollInterval,
      onAlertRecorded: () {
        if (mounted &&
            generation == _sessionGeneration &&
            _activeContentUserId == userId) {
          unawaited(_notificationsCubit.loadNotifications(userId: userId));
          _dashboardBloc.add(const DashboardRefreshRequested());
          unawaited(_receiptsCubit.loadReceipts(userId: userId));
        }
      },
      onBeforePoll: () async {
        final refreshed = await widget.dependencies.authRepository
            .refreshUser();
        if (!mounted || generation != _sessionGeneration) {
          return false;
        }
        if (refreshed == null) {
          _authBloc.add(const AuthSessionChanged(null));
          return false;
        }
        if (refreshed != _authBloc.state.user) {
          _authBloc.add(AuthSessionChanged(refreshed));
        }
        return refreshed.accountState == AccountState.active;
      },
    );
    _poller = poller;
    unawaited(poller.start(userId: userId));
  }

  void _stopPoller() {
    _poller?.stop();
    _poller = null;
    _pollerUserId = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_authStateSubscription?.cancel());
    _stopPoller();
    _appRouter.dispose();
    unawaited(_dashboardBloc.close());
    unawaited(_kioskCubit.close());
    unawaited(_profileCubit.close());
    unawaited(_receiptsCubit.close());
    unawaited(_notificationsCubit.close());
    unawaited(_authBloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.dependencies;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AppConfig>.value(value: deps.config),
        RepositoryProvider<ServerAddressStore>.value(
          value: deps.serverAddressStore,
        ),
        RepositoryProvider<MediaPickerService>.value(
          value: deps.mediaPickerService,
        ),
        RepositoryProvider<AuthRepository>.value(value: deps.authRepository),
        RepositoryProvider<FaceEnrolmentRepository>.value(
          value: deps.faceEnrolmentRepository,
        ),
        RepositoryProvider<DashboardRepository>.value(
          value: deps.dashboardRepository,
        ),
        RepositoryProvider<KioskRepository>.value(value: deps.kioskRepository),
        RepositoryProvider<ProfileRepository>.value(
          value: deps.profileRepository,
        ),
        RepositoryProvider<ReceiptRepository>.value(
          value: deps.receiptRepository,
        ),
        RepositoryProvider<NotificationRepository>.value(
          value: deps.notificationRepository,
        ),
        RepositoryProvider<NotificationPermissionService>.value(
          value: deps.notificationPermissionService,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: _authBloc),
          BlocProvider<DashboardBloc>.value(value: _dashboardBloc),
          BlocProvider<KioskCubit>.value(value: _kioskCubit),
          BlocProvider<ProfileCubit>.value(value: _profileCubit),
          BlocProvider<ReceiptsCubit>.value(value: _receiptsCubit),
          BlocProvider<NotificationsCubit>.value(value: _notificationsCubit),
        ],
        child: MaterialApp.router(
          title: 'SFG Mobile',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: _appRouter.router,
        ),
      ),
    );
  }
}
