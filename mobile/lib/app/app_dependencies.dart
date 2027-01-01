import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Composition root holding one abstract repository interface per data source.
class AppDependencies {
  AppDependencies({
    required this.config,
    required this.authRepository,
    required this.faceEnrolmentRepository,
    required this.dashboardRepository,
    required this.kioskRepository,
    required this.locationService,
    required this.profileRepository,
    required this.receiptRepository,
    required this.notificationRepository,
  });

  factory AppDependencies.fake(
    AppConfig config, {
    LocationService? locationService,
  }) {
    return AppDependencies(
      config: config,
      authRepository: FakeAuthRepository(),
      faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
      dashboardRepository: FakeDashboardRepository(),
      kioskRepository: FakeKioskRepository(),
      locationService: locationService ?? FakeLocationService(),
      profileRepository: FakeProfileRepository(),
      receiptRepository: FakeReceiptRepository(),
      notificationRepository: FakeNotificationRepository(),
    );
  }

  final AppConfig config;
  final AuthRepository authRepository;
  final FaceEnrolmentRepository faceEnrolmentRepository;
  final DashboardRepository dashboardRepository;
  final KioskRepository kioskRepository;
  final LocationService locationService;
  final ProfileRepository profileRepository;
  final ReceiptRepository receiptRepository;
  final NotificationRepository notificationRepository;

  void dispose() {
    authRepository.dispose();
    dashboardRepository.dispose();
  }
}
