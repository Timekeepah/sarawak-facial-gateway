import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('12 reopening a v4 cache must scrub full identifiers', () async {
    final path = '${(await dir()).path}/v4.db';
    final prior = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: path,
    );
    await prior.upsertCachedProfile({
      'user_id': 'A',
      'display_name': 'Fixture',
      'ic_number': 'synthetic',
      'email': 'fixture',
      'ic_number_masked': 'masked',
      'profile_state': 'active',
      'enrolment_status': 'active',
      'updated_at': '2026-01-01',
    });
    // Keep this fixture at v4 after the production database version increases.
    await (await prior.database).setVersion(4);
    await prior.close();
    final d = SfgLocalDb(
      databaseFactory: databaseFactoryFfi,
      databasePath: path,
    );
    addTearDown(d.close);
    final p = await d.getCachedProfile('A');
    // Either deleting the row or scrubbing the two fields protects the owner.
    expect([p?['email'] ?? '', p?['ic_number'] ?? ''], ['', '']);
  });
}
