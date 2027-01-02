import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/presentation/login_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/register_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/review_activate_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/set_pin_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/splash_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/suspended_screen.dart';
import 'package:sfg_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';
import 'package:sfg_mobile/features/face_scan/presentation/face_scan_screen.dart';
import 'package:sfg_mobile/features/help/presentation/help_video_screen.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosk_detail_screen.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosks_screen.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/profile/presentation/change_pin_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/data_storage_screen.dart';
import 'package:sfg_mobile/features/profile/presentation/profile_screen.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipts_screen.dart';

import '../helpers/fake_tile_provider.dart';

class _StubHelpVideoController extends HelpVideoController {
  bool _initialized = false;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isPlaying => false;

  @override
  Duration get position => const Duration(seconds: 5);

  @override
  Duration get duration => const Duration(seconds: 35);

  @override
  double get aspectRatio => 16 / 9;

  @override
  Future<void> initialize() async {
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(Duration target) async {}

  @override
  Widget buildVideoView() => const ColoredBox(color: AppColors.orange600);
}

Widget _wrapScreen({
  required Widget child,
  required AuthBloc authBloc,
  required DashboardBloc dashboardBloc,
  required KioskCubit kioskCubit,
  required ReceiptsCubit receiptsCubit,
  required ProfileCubit profileCubit,
  required NotificationsCubit notificationsCubit,
  required FaceEnrolmentRepository faceRepo,
  required KioskRepository kioskRepo,
  required ReceiptRepository receiptRepo,
  required ProfileRepository profileRepo,
}) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<AppConfig>.value(
        value: const AppConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          faceApiBaseUrl: '',
          environment: 'test',
        ),
      ),
      RepositoryProvider<ServerAddressStore>.value(
        value: InMemoryServerAddressStore(),
      ),
      RepositoryProvider<FaceEnrolmentRepository>.value(value: faceRepo),
      RepositoryProvider<KioskRepository>.value(value: kioskRepo),
      RepositoryProvider<ReceiptRepository>.value(value: receiptRepo),
      RepositoryProvider<ProfileRepository>.value(value: profileRepo),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<DashboardBloc>.value(value: dashboardBloc),
        BlocProvider<KioskCubit>.value(value: kioskCubit),
        BlocProvider<ReceiptsCubit>.value(value: receiptsCubit),
        BlocProvider<ProfileCubit>.value(value: profileCubit),
        BlocProvider<NotificationsCubit>.value(value: notificationsCubit),
      ],
      child: MaterialApp(theme: AppTheme.light, home: child),
    ),
  );
}

void main() {
  for (final size in const [Size(360, 800), Size(411, 890), Size(600, 900)]) {
    testWidgets(
      'all screens render with zero overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final authRepo = FakeAuthRepository();
        final dashRepo = FakeDashboardRepository();
        final faceRepo = FakeFaceEnrolmentRepository();
        final kioskRepo = FakeKioskRepository();
        final receiptRepo = FakeReceiptRepository();
        final profileRepo = FakeProfileRepository();
        final notifRepo = FakeNotificationRepository();

        final authBloc = AuthBloc(authRepository: authRepo);
        final dashboardBloc = DashboardBloc(dashboardRepository: dashRepo)
          ..add(const DashboardSubscriptionRequested());
        final kioskCubit = KioskCubit(
          kioskRepository: kioskRepo,
          locationService: FakeLocationService(),
        );
        final receiptsCubit = ReceiptsCubit(receiptRepository: receiptRepo);
        final profileCubit = ProfileCubit(
          profileRepository: profileRepo,
          mediaPickerService: FakeMediaPickerService(),
        );
        final notificationsCubit = NotificationsCubit(
          notificationRepository: notifRepo,
        );

        addTearDown(() {
          notificationsCubit.close();
          profileCubit.close();
          receiptsCubit.close();
          kioskCubit.close();
          dashboardBloc.close();
          authBloc.close();
          dashRepo.dispose();
          authRepo.dispose();
        });

        await kioskCubit.loadKiosks();
        await receiptsCubit.loadReceipts();
        await profileCubit.loadProfile();
        await notificationsCubit.loadNotifications();

        final screens = <String, Widget>{
          'SplashScreen': const SplashScreen(),
          'WelcomeScreen': const WelcomeScreen(),
          'LoginScreen': const LoginScreen(),
          'RegisterScreen': const RegisterScreen(),
          'FaceScanScreen': FaceScanScreen(
            purpose: BiometricPurpose.enrol,
            onCompleted: () {},
            cameraControllerFactory: () => FakeCameraCaptureController(
              sampleImageBytes: kTransparentTilePng,
            ),
          ),
          'SetPinScreen': const SetPinScreen(),
          'ReviewActivateScreen': const ReviewActivateScreen(),
          'SuspendedScreen': const SuspendedScreen(),
          'DashboardScreen': const DashboardScreen(),
          'KiosksScreen': KiosksScreen(tileProvider: FakeTileProvider()),
          'KioskDetailScreen': KioskDetailScreen(
            kioskId: 'SFG-KIOSK-001',
            tileProvider: FakeTileProvider(),
          ),
          'ReceiptsScreen': const ReceiptsScreen(),
          'ReceiptDetailScreen': ReceiptDetailScreen(
            receiptId: 'rcp-001',
            tileProvider: FakeTileProvider(),
          ),
          'ProfileScreen': const ProfileScreen(),
          'DataStorageScreen': const DataStorageScreen(),
          'ChangePinScreen': const ChangePinScreen(),
          'NotificationsScreen': const NotificationsScreen(),
          'HelpVideoScreen': const HelpVideoScreen(
            controllerFactory: _StubHelpVideoController.new,
          ),
        };

        for (final entry in screens.entries) {
          await tester.pumpWidget(
            _wrapScreen(
              child: entry.value,
              authBloc: authBloc,
              dashboardBloc: dashboardBloc,
              kioskCubit: kioskCubit,
              receiptsCubit: receiptsCubit,
              profileCubit: profileCubit,
              notificationsCubit: notificationsCubit,
              faceRepo: faceRepo,
              kioskRepo: kioskRepo,
              receiptRepo: receiptRepo,
              profileRepo: profileRepo,
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.takeException(),
            isNull,
            reason:
                '${entry.key} threw/overflowed at ${size.width.toInt()}x${size.height.toInt()}',
          );

          if (entry.key == 'FaceScanScreen') {
            final consentButton = find.byKey(
              const Key('face_scan_agree_button'),
            );
            if (consentButton.evaluate().isNotEmpty) {
              await tester.ensureVisible(consentButton);
              await tester.tap(consentButton);
              await tester.pump(const Duration(milliseconds: 150));
              expect(
                tester.takeException(),
                isNull,
                reason:
                    'FaceScanScreen capture view overflowed at ${size.width.toInt()}x${size.height.toInt()}',
              );
            }
          }
        }
      },
    );
  }
}
