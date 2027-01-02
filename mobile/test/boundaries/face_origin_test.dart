import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 3
  test(
    'unapproved stored endpoint must not override approved build origin',
    () async {
      final store = InMemoryServerAddressStore(
        initialOverride: 'https://other.invalid',
      );
      final resolver = FaceApiEndpointResolver(
        store: store,
        defaultBaseUrl: 'https://approved.invalid',
      );
      expect(await resolver.resolve(), 'https://approved.invalid');
    },
  );
}
