import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/receipts/data/caching_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

class Remote extends Mock implements ReceiptRemoteDataSource {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('8 A reload after switching back rejects pre-logout answer', () async {
    final d = tempdb(),
        remote = Remote(),
        reply = Completer<List<ReceiptRecord>>();
    String? who = 'A';
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) => reply.future);
    final repo = CachingReceiptRepository(
      remoteDataSource: remote,
      localDb: d,
      currentUserIdProvider: () => who,
    );
    final pending = repo.loadReceipts();
    await pumpEventQueue();
    who = null;
    await d.deleteAllDataForUser('A');
    who = 'A';
    when(() => remote.fetchReceiptsForUser('A'))
        .thenAnswer((_) async => [receipt('A', id: 'current')]);
    await repo.loadReceipts();
    reply.complete([receipt('A', id: 'stale')]);
    await pending;
    expect((await d.getReceiptsForUser('A')).single['id'], 'current');
  });
}
