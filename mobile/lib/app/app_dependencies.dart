import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/core/models/session_epoch.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/fake_dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/data/supabase_dashboard_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/fake_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/live_face_enrolment_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/caching_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/notifications/data/fake_notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/notification_permission_service.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/notifications/data/sqlite_notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/supabase_profile_repository.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/supabase_receipt_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    required this.mediaPickerService,
    required this.receiptRepository,
    required this.notificationRepository,
    required this.localNotificationService,
    required this.serverAddressStore,
    NotificationPermissionService? notificationPermissionService,
    this.localDb,
  }) : notificationPermissionService =
           notificationPermissionService ?? FakeNotificationPermissionService();

  factory AppDependencies.fake(
    AppConfig config, {
    LocationService? locationService,
    MediaPickerService? mediaPickerService,
    LocalNotificationService? localNotificationService,
    NotificationPermissionService? notificationPermissionService,
    ServerAddressStore? serverAddressStore,
    SfgLocalDb? localDb,
  }) {
    final fakeAuth = FakeAuthRepository();
    return AppDependencies(
      config: config,
      authRepository: fakeAuth,
      faceEnrolmentRepository: FakeFaceEnrolmentRepository(),
      dashboardRepository: FakeDashboardRepository(),
      kioskRepository: FakeKioskRepository(),
      locationService: locationService ?? FakeLocationService(),
      profileRepository: FakeProfileRepository(
        currentUserProvider: () => fakeAuth.currentUserSync,
      ),
      mediaPickerService: mediaPickerService ?? FakeMediaPickerService(),
      receiptRepository: FakeReceiptRepository(),
      notificationRepository: FakeNotificationRepository(),
      localNotificationService:
          localNotificationService ?? FakeLocalNotificationService(),
      notificationPermissionService:
          notificationPermissionService ?? FakeNotificationPermissionService(),
      serverAddressStore: serverAddressStore ?? InMemoryServerAddressStore(),
      localDb: localDb,
    );
  }

  /// Live Supabase + `/biometric/*` + SQLite composition root.
  factory AppDependencies.live(
    AppConfig config, {
    SupabaseClient? supabaseClient,
    ServerAddressStore? serverAddressStore,
    NotificationPermissionService? notificationPermissionService,
    SfgLocalDb? localDb,
  }) {
    final client = supabaseClient ?? Supabase.instance.client;
    final store = serverAddressStore ?? SecureServerAddressStore();
    final resolver = FaceApiEndpointResolver(
      store: store,
      defaultBaseUrl: config.faceApiBaseUrl,
      allowedOverrideHosts: config.parsedAllowedFaceHosts,
      allowOverride: !kReleaseMode,
    );
    final db = localDb ?? SfgLocalDb();
    final sessionEpoch = SessionEpoch();
    final apiClient = BiometricApiClient(
      baseUrlResolver: resolver.resolve,
      accessTokenResolver: () async => client.auth.currentSession?.accessToken,
    );
    final kioskRepo = CachingKioskRepository(
      remoteDataSource: SupabaseKioskRemoteDataSource(client: client),
      localDb: db,
    );
    final receiptRepo = CachingReceiptRepository(
      remoteDataSource: SupabaseReceiptRemoteDataSource(client: client),
      localDb: db,
      currentUserIdProvider: () => client.auth.currentUser?.id,
      sessionEpoch: sessionEpoch,
    );
    final notificationRepo = SqliteNotificationRepository(
      localDb: db,
      currentUserIdProvider: () => client.auth.currentUser?.id,
      sessionEpoch: sessionEpoch,
    );

    final profileRepo = SupabaseProfileRepository(
      client: client,
      sessionEpoch: sessionEpoch,
    );

    return AppDependencies(
      config: config,
      authRepository: SupabaseAuthRepository(
        client: client,
        localDb: db,
        sessionEpoch: sessionEpoch,
        onSignOutCleanup: profileRepo.clearLocalDataForUser,
      ),
      faceEnrolmentRepository: LiveFaceEnrolmentRepository(
        supabaseClient: client,
        apiClient: apiClient,
      ),
      dashboardRepository: SupabaseDashboardRepository(client: client),
      kioskRepository: kioskRepo,
      locationService: GeolocatorLocationService(),
      profileRepository: profileRepo,
      mediaPickerService: ImagePickerMediaService(),
      receiptRepository: receiptRepo,
      notificationRepository: notificationRepo,
      localNotificationService: FlutterLocalNotificationService(),
      notificationPermissionService:
          notificationPermissionService ??
          DeviceNotificationPermissionService(localDb: db),
      serverAddressStore: store,
      localDb: db,
    );
  }

  final AppConfig config;
  final AuthRepository authRepository;
  final FaceEnrolmentRepository faceEnrolmentRepository;
  final DashboardRepository dashboardRepository;
  final KioskRepository kioskRepository;
  final LocationService locationService;
  final ProfileRepository profileRepository;
  final MediaPickerService mediaPickerService;
  final ReceiptRepository receiptRepository;
  final NotificationRepository notificationRepository;
  final LocalNotificationService localNotificationService;
  final NotificationPermissionService notificationPermissionService;
  final ServerAddressStore serverAddressStore;
  final SfgLocalDb? localDb;

  void dispose() {
    authRepository.dispose();
    dashboardRepository.dispose();
    final db = localDb;
    if (db != null) {
      unawaited(db.close());
    }
  }
}
