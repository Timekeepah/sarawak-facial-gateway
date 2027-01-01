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
  });

  final AppDependencies dependencies;
  final CameraCaptureController Function()? cameraControllerFactory;
  final TileProvider? mapTileProvider;
  final bool enableNotificationPoller;

  @override
  State<SfgApp> createState() => _SfgAppState();
}

class _SfgAppState extends State<SfgApp> {
  late final AuthBloc _authBloc;
  late final AppRouter _appRouter;
  TransactionNotificationPoller? _poller;
  String? _pollerUserId;
  StreamSubscription<AuthState>? _authPollerSubscription;

  @override
  void initState() {
    super.initState();
    _authBloc = AuthBloc(authRepository: widget.dependencies.authRepository)
      ..add(const AuthSessionRequested());
    _appRouter = AppRouter(
      authBloc: _authBloc,
      cameraControllerFactory: widget.cameraControllerFactory,
      mapTileProvider: widget.mapTileProvider,
    );

    if (widget.enableNotificationPoller) {
      unawaited(_safeInitNotifications());
      _authPollerSubscription = _authBloc.stream.listen(_syncPollerState);
      _syncPollerState(_authBloc.state);
    }
  }

  Future<void> _safeInitNotifications() async {
    try {
      await widget.dependencies.localNotificationService.initialize();
    } catch (_) {
      // Keep app running cleanly if notification initialization is unavailable.
    }
  }

  void _syncPollerState(AuthState authState) {
    if (!widget.enableNotificationPoller) {
      return;
    }
    final user = authState.user;
    if (authState.status == AuthStatus.authenticated &&
        user != null &&
        user.accountState == AccountState.active) {
      if (_pollerUserId == user.id && _poller != null) {
        return;
      }
      _poller?.stop();
      _pollerUserId = user.id;
      final poller = TransactionNotificationPoller(
        receiptRepository: widget.dependencies.receiptRepository,
        notificationService: widget.dependencies.localNotificationService,
      );
      _poller = poller;
      unawaited(poller.start(userId: user.id));
    } else {
      _poller?.stop();
      _poller = null;
      _pollerUserId = null;
    }
  }

  @override
  void dispose() {
    unawaited(_authPollerSubscription?.cancel());
    _poller?.stop();
    _appRouter.dispose();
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
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: _authBloc),
          BlocProvider<DashboardBloc>(
            create: (_) =>
                DashboardBloc(dashboardRepository: deps.dashboardRepository)
                  ..add(const DashboardSubscriptionRequested()),
          ),
          BlocProvider<KioskCubit>(
            create: (_) => KioskCubit(
              kioskRepository: deps.kioskRepository,
              locationService: deps.locationService,
            )..loadKiosks(),
          ),
          BlocProvider<ProfileCubit>(
            create: (_) => ProfileCubit(
              profileRepository: deps.profileRepository,
              mediaPickerService: deps.mediaPickerService,
            )..loadProfile(),
          ),
          BlocProvider<ReceiptsCubit>(
            create: (_) =>
                ReceiptsCubit(receiptRepository: deps.receiptRepository)
                  ..loadReceipts(),
          ),
          BlocProvider<NotificationsCubit>(
            create: (_) => NotificationsCubit(
              notificationRepository: deps.notificationRepository,
            )..loadNotifications(),
          ),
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
