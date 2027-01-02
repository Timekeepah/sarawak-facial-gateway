import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

class _Remote extends Mock implements ReceiptRemoteDataSource {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('F5 a delayed load in the same login preserves a later saved purchase offline', () async {
    final db = tempdb();
    final remote = _Remote();
    final repo = CachingReceiptRepository(
      remoteDataSource: remote,
      localDb: db,
      currentUserIdProvider: () => 'A',
    );
    final morning = receipt('A', id: 'morning');
    final lunch = receipt('A', id: 'lunch');
    final first = Completer<List<ReceiptRecord>>();
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) => first.future);
    final pending = repo.loadReceipts();
    await pumpEventQueue();

    // A second read sees the purchase and saves both receipts first.
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) async => [lunch, morning]);
    expect((await repo.loadReceipts()).receipts, hasLength(2));
    expect(await db.getReceiptByIdForUser('A', 'lunch'), isNotNull);
    first.complete([morning]);
    expect((await pending).receipts.map((r) => r.id), contains('morning'));

    when(() => remote.fetchReceiptsForUser('A'))
        .thenThrow(StateError('Offline'));
    final cached = await repo.loadReceipts();
    expect(cached.isOffline, isTrue);
    expect(
      cached.receipts.map((r) => r.id),
      unorderedEquals(['morning', 'lunch']),
    );
  });
}
