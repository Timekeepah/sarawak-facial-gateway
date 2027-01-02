import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 8
  test('a late fetch cannot recreate deleted receipts after logout', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final remote = Remote(), delayed = Completer<List<ReceiptRecord>>();
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) => delayed.future);
    String? id = 'A';
    final repo = CachingReceiptRepository(
      remoteDataSource: remote,
      localDb: db,
      currentUserIdProvider: () => id,
    );
    final pending = repo.loadReceipts();
    await db.deleteAllDataForUser('A');
    id = null;
    delayed.complete([receipt('A')]);
    await pending;
    expect((await db.getReceiptsForUser('A')).length, 0);
  });
  // Finding 11
  test('online and cached receipt methods match', () async {
    final db = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final remote = Remote();
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) async => [receipt('A')]);
    final repo = CachingReceiptRepository(
      remoteDataSource: remote,
      localDb: db,
      currentUserIdProvider: () => 'A',
    );
    final live = (await repo.loadReceipts()).receipts.single;
    final cached = await repo.getReceiptById('A');
    expect(cached!.authMethod, 'guardian_pin');
    expect(live.authMethod, cached.authMethod);
  });
  // Finding 10
  test(
    'upgrading must discard old kiosk-derived positions before offline use',
    () async {
      final dir = await Directory.systemTemp.createTemp('sfg-review');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/offline.db';
      final prior = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, _) async {
            await d.execute('''CREATE TABLE receipts (
              id TEXT PRIMARY KEY,
              user_id TEXT NOT NULL,
              reference TEXT NOT NULL,
              type TEXT NOT NULL,
              status TEXT NOT NULL,
              amount REAL NOT NULL,
              balance_after REAL NOT NULL,
              merchant_name TEXT,
              kiosk_id TEXT,
              merchant_location TEXT,
              latitude REAL,
              longitude REAL,
              created_at TEXT NOT NULL
            )
          ''');
            await d.insert('receipts', {
              'user_id': 'A',
              'id': 'tx',
              'reference': 'test',
              'type': 'purchase',
              'status': 'completed',
              'amount': 1,
              'balance_after': 1,
              'created_at': '2026-01-01T00:00:00Z',
              'merchant_location': 'current kiosk',
              'latitude': 2.2,
              'longitude': 3.3,
            });
          },
        ),
      );
      await prior.close();
      final db = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: path,
      );
      addTearDown(db.close);
      final row = await db.getReceiptByIdForUser('A', 'tx');
      expect(row?['latitude'], isNull);
    },
  );
}
