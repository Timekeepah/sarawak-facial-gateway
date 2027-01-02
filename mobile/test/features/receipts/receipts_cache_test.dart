import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipts_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/fake_tile_provider.dart';

class _ScriptedRemoteReceipts implements ReceiptRemoteDataSource {
  _ScriptedRemoteReceipts({required this.rowsByUser});

  final Map<String, List<ReceiptRecord>> rowsByUser;
  bool shouldThrowOffline = false;

  @override
  Future<List<ReceiptRecord>> fetchReceiptsForUser(String userId) async {
    if (shouldThrowOffline) {
      throw Exception('offline');
    }
    return rowsByUser[userId] ?? const [];
  }
}

void main() {
  sqfliteFfiInit();

  group('F5 receipts SQLite cache', () {
    late SfgLocalDb localDb;
    late _ScriptedRemoteReceipts remote;
    late CachingReceiptRepository repo;
    String? activeUserId;

    setUp(() {
      localDb = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      remote = _ScriptedRemoteReceipts(
        rowsByUser: {
          'user-a': [
            ReceiptRecord(
              id: 'tx-a-1',
              userId: 'user-a',
              reference: 'SFG-A-001',
              type: 'purchase',
              merchantName: 'Waterfront Demo',
              merchantLocation: 'Kuching',
              kioskId: 'SFG-KIOSK-001',
              latitude: 1.5588,
              longitude: 110.3446,
              amountMyr: 12.50,
              balanceAfter: 87.50,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 10),
              isCachedOffline: false,
            ),
          ],
          'user-b': [
            ReceiptRecord(
              id: 'tx-b-1',
              userId: 'user-b',
              reference: 'SFG-B-999',
              type: 'topup',
              merchantName: 'Other User Top-Up',
              amountMyr: 50.00,
              balanceAfter: 50.00,
              status: 'COMPLETED',
              issuedAt: DateTime(2027, 1, 1, 11),
              isCachedOffline: false,
            ),
          ],
        },
      );
      activeUserId = 'user-a';
      repo = CachingReceiptRepository(
        remoteDataSource: remote,
        localDb: localDb,
        currentUserIdProvider: () => activeUserId,
      );
    });

    tearDown(() async {
      await localDb.close();
    });

    test(
      'online load caches rows and offline read shows saved receipts',
      () async {
        final online = await repo.loadReceipts();
        expect(online.isOffline, isFalse);
        expect(online.receipts.map((r) => r.id), ['tx-a-1']);

        remote.shouldThrowOffline = true;
        final offline = await repo.loadReceipts();
        expect(offline.isOffline, isTrue);
        expect(offline.receipts.map((r) => r.id), ['tx-a-1']);
        expect(offline.receipts.first.latitude, 1.5588);
      },
    );

    test('hides another user cached rows strictly by user_id', () async {
      activeUserId = 'user-a';
      await repo.loadReceipts();

      activeUserId = 'user-b';
      await repo.loadReceipts();

      remote.shouldThrowOffline = true;
      activeUserId = 'user-a';
      final userAReceipts = await repo.loadReceipts();
      expect(userAReceipts.isOffline, isTrue);
      expect(userAReceipts.receipts.map((r) => r.id), ['tx-a-1']);
      expect(userAReceipts.receipts.any((r) => r.id == 'tx-b-1'), isFalse);
    });

    testWidgets('shows exact offline banner and empty state', (tester) async {
      remote.shouldThrowOffline = true;
      final cubit = ReceiptsCubit(receiptRepository: repo);
      addTearDown(cubit.close);
      await tester.runAsync(() => cubit.loadReceipts(userId: 'user-a'));

      await tester.pumpWidget(
        BlocProvider<ReceiptsCubit>.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ReceiptsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('You are offline. Showing receipts saved on this phone.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('receipts_empty_text')), findsOneWidget);
    });

    testWidgets('kiosk payment receipt renders map pin at kiosk coordinates', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final loaded = await tester.runAsync(
        () => repo.loadReceipts(userId: 'user-a'),
      );
      final inMemoryRepo = _InMemoryReceiptRepo(loaded!.receipts);

      await tester.pumpWidget(
        RepositoryProvider<ReceiptRepository>.value(
          value: inMemoryRepo,
          child: MaterialApp(
            theme: AppTheme.light,
            home: ReceiptDetailScreen(
              receiptId: 'tx-a-1',
              tileProvider: FakeTileProvider(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sfg_map_pin')), findsOneWidget);
      expect(
        find.text(
          'Paid here. The pin stays where the payment was made, even if the kiosk moves later.',
        ),
        findsOneWidget,
      );
    });
  });
}

class _InMemoryReceiptRepo implements ReceiptRepository {
  _InMemoryReceiptRepo(this._items);
  final List<ReceiptRecord> _items;

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => _items;

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(receipts: _items, isOffline: false);

  @override
  Future<void> syncReceipts({String? userId}) async {}
}
