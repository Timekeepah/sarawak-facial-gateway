import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Composition root holding one abstract repository interface per data source.
///
/// Step 1 intentionally wires fake in-memory repositories only. Once the shared
/// contract is finalized, initialize `Supabase.initialize(...)` only when
/// `config.hasSupabaseConfig` is true and swap in `Supabase*Repository`
/// implementations here without changing BLoCs or screens.
class AppDependencies {
  AppDependencies({
    required this.config,
    required this.authRepository,
    required this.dashboardRepository,
    required this.kioskRepository,
    required this.profileRepository,
    required this.receiptRepository,
    required this.notificationRepository,
  });

  factory AppDependencies.fake(AppConfig config) {
    return AppDependencies(
      config: config,
      authRepository: FakeAuthRepository(),
      dashboardRepository: FakeDashboardRepository(),
      kioskRepository: FakeKioskRepository(),
      profileRepository: FakeProfileRepository(),
      receiptRepository: FakeReceiptRepository(),
      notificationRepository: FakeNotificationRepository(),
    );
  }

  final AppConfig config;
  final AuthRepository authRepository;
  final DashboardRepository dashboardRepository;
  final KioskRepository kioskRepository;
  final ProfileRepository profileRepository;
  final ReceiptRepository receiptRepository;
  final NotificationRepository notificationRepository;

  void dispose() {
    authRepository.dispose();
    dashboardRepository.dispose();
  }
}
