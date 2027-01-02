import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 6
  test('kiosk rows support RPC booleans and cached integers', () {
    for (final flag in [1, 0, true, false]) {
      expect(
        KioskLocation.fromDbRow({
          'id': 'k',
          'latitude': 1.2,
          'longitude': 110.3,
          'is_active': flag,
        }).isActive,
        flag == 1 || flag == true,
      );
    }
  });
}
