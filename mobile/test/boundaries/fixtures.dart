// Run flutter test test/boundaries. Each block names its review finding.
// Finding 12 needs a device storage audit and has no automated case.
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, GoTrueClient;

class Receipts extends Mock implements ReceiptRepository {}

class Profiles extends Mock implements ProfileRepository {}

class Inbox extends Mock implements NotificationRepository {}

class Dashboard extends Mock implements DashboardRepository {}

class Remote extends Mock implements ReceiptRemoteDataSource {}

ReceiptRecord receipt(
  String owner, {
  String? id,
  int minute = 1,
  String status = 'completed',
}) => ReceiptRecord(
  id: id ?? owner,
  userId: owner,
  reference: 'synthetic',
  merchantName: 'Demo',
  amountMyr: 1,
  issuedAt: DateTime.utc(2026, 1, 1, 0, minute),
  status: status,
  isCachedOffline: false,
  authMethod: 'guardian_pin',
  type: 'purchase',
);
ReceiptLoadResult rows(List<ReceiptRecord> items) =>
    ReceiptLoadResult(receipts: items, isOffline: false);
CitizenProfile profile(String id) => CitizenProfile(
  userId: id,
  displayName: id,
  icNumberMasked: '',
  enrolmentStatus: '',
);
AppNotification notice(String id) => AppNotification(
  id: id,
  title: id,
  body: id,
  createdAt: DateTime.utc(2026),
  isRead: false,
);
DashboardSnapshot balance(String id) => DashboardSnapshot(
  greetingName: id,
  wallet: WalletSummary(
    currency: 'MYR',
    availableBalance: id == 'A' ? 100 : 2,
    familyMemberCount: 0,
  ),
  recentActivity: const [],
);

class Picker extends Mock implements MediaPickerService {}

class Client extends Mock implements SupabaseClient {}

class Auth extends Mock implements GoTrueClient {}
