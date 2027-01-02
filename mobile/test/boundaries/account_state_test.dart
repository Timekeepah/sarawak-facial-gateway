import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';
import 'package:sfg_mobile/features/notifications/data/notification_repository.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 1
  test('late receipt from A must not replace B', () async {
    final repo = Receipts(), delayed = Completer<ReceiptLoadResult>();
    when(() => repo.loadReceipts(userId: 'A'))
        .thenAnswer((_) => delayed.future);
    when(() => repo.loadReceipts(userId: 'B'))
        .thenAnswer((_) async => rows([receipt('B')]));
    final c = ReceiptsCubit(receiptRepository: repo);
    addTearDown(c.close);
    final pending = c.loadReceipts(userId: 'A');
    c.clear();
    await c.loadReceipts(userId: 'B');
    expect(c.state.receipts.single.userId, 'B');
    delayed.complete(rows([receipt('A')]));
    await pending;
    expect(c.state.receipts.single.userId, 'B');
  });
  test('late profile from A must not replace B', () async {
    final repo = Profiles(), delayed = Completer<CitizenProfile>();
    when(() => repo.getProfile(userId: 'A')).thenAnswer((_) => delayed.future);
    when(() => repo.getProfile(userId: 'B'))
        .thenAnswer((_) async => profile('B'));
    final c = ProfileCubit(profileRepository: repo);
    addTearDown(c.close);
    final pending = c.loadProfile(userId: 'A');
    c.clear();
    await c.loadProfile(userId: 'B');
    expect(c.state.profile!.userId, 'B');
    delayed.complete(profile('A'));
    await pending;
    expect(c.state.profile!.userId, 'B');
  });
  test('late inbox from A must not replace B', () async {
    final repo = Inbox(), delayed = Completer<List<AppNotification>>();
    when(() => repo.listNotifications(userId: 'A'))
        .thenAnswer((_) => delayed.future);
    when(() => repo.listNotifications(userId: 'B'))
        .thenAnswer((_) async => [notice('B')]);
    final c = NotificationsCubit(notificationRepository: repo);
    addTearDown(c.close);
    final pending = c.loadNotifications(userId: 'A');
    c.clear();
    await c.loadNotifications(userId: 'B');
    expect(c.state.items.single.id, 'B');
    delayed.complete([notice('A')]);
    await pending;
    expect(c.state.items.single.id, 'B');
  });
  test('late dashboard from A must not replace B', () async {
    final repo = Dashboard(), delayed = Completer<DashboardSnapshot>();
    var a = true;
    when(() => repo.refresh())
        .thenAnswer((_) => a ? delayed.future : Future.value(balance('B')));
    when(() => repo.watchDashboard()).thenAnswer((_) => const Stream.empty());
    final c = DashboardBloc(dashboardRepository: repo);
    addTearDown(c.close);
    c.add(const DashboardSubscriptionRequested());
    await pumpEventQueue();
    c.add(const DashboardCleared());
    await pumpEventQueue();
    a = false;
    c.add(const DashboardSubscriptionRequested());
    await pumpEventQueue();
    expect(c.state.snapshot!.wallet.availableBalance, 2);
    delayed.complete(balance('A'));
    await pumpEventQueue();
    expect(c.state.snapshot!.wallet.availableBalance, 2);
  });
}
