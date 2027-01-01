import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/router/app_router.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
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
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class SfgApp extends StatefulWidget {
  const SfgApp({
    super.key,
    required this.dependencies,
    this.cameraControllerFactory,
    this.mapTileProvider,
  });

  final AppDependencies dependencies;
  final CameraCaptureController Function()? cameraControllerFactory;
  final TileProvider? mapTileProvider;

  @override
  State<SfgApp> createState() => _SfgAppState();
}

class _SfgAppState extends State<SfgApp> {
  late final AuthBloc _authBloc;
  late final AppRouter _appRouter;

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
  }

  @override
  void dispose() {
    _appRouter.dispose();
    unawaited(_authBloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deps = widget.dependencies;
    return MultiRepositoryProvider(
      providers: [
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
            create: (_) =>
                ProfileCubit(profileRepository: deps.profileRepository)
                  ..loadProfile(),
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
