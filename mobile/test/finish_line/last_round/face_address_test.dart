import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as net;
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    '3 refuse non HTTPS build default before sending authorization',
    () async {
      final dispatched = <String>[];
      try {
        final resolver = FaceApiEndpointResolver(
          store: InMemoryServerAddressStore(),
          defaultBaseUrl: 'http://demo.invalid',
          allowOverride: false,
        );
        final api = BiometricApiClient(
          baseUrlResolver: resolver.resolve,
          accessTokenResolver: () async => 'fixture',
          httpClient: net.MockClient((r) async {
            if (r.headers.containsKey('Authorization')) {
              dispatched.add(r.url.scheme);
            }
            return http.Response('{}', 403, request: r);
          }),
        );
        await api.getStatus();
      } on ArgumentError {
        // Rejecting invalid configuration at construction is safe.
      } on Exception {
        /* A rejected URL or mock 403 is expected. */
      }
      expect(dispatched, isEmpty);
    },
  );
}
