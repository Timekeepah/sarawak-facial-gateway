import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sfg_mobile/features/face_scan/data/biometric_api_client.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

void main() {
  group('BiometricApiClient', () {
    test(
      'runs session, multipart capture, complete, cancel, and status',
      () async {
        final seenRequests = <String>[];
        final seenAuthHeaders = <String?>[];
        final seenContentTypes = <String?>[];

        final mockClient = MockClient((request) async {
          seenRequests.add('${request.method} ${request.url.path}');
          seenAuthHeaders.add(request.headers['Authorization']);
          seenContentTypes.add(request.headers['content-type']);

          if (request.url.path == '/biometric/session') {
            return http.Response(
              jsonEncode({
                'session_id': 'sess-1',
                'nonce': 'nonce-1',
                'purpose': 'enrol',
                'required_positions': ['front', 'right', 'left'],
                'positions_complete': <String>[],
              }),
              200,
            );
          }
          if (request.url.path == '/biometric/capture') {
            expect(request.bodyBytes, isNotEmpty);
            return http.Response(
              jsonEncode({
                'capture_status': 'CAPTURE_READY',
                'liveness_status': 'PAD_LIVE',
                'positions_complete': ['front'],
                'templates_accepted': 1,
                'required_positions': ['front', 'right', 'left'],
              }),
              200,
            );
          }
          if (request.url.path == '/biometric/complete') {
            return http.Response(
              jsonEncode({
                'enrolment_status': 'ENROLMENT_COMPLETED',
                'template_status': 'ACTIVE',
                'templates_stored': 3,
                'next_step': 'pending_pin',
              }),
              200,
            );
          }
          if (request.url.path == '/biometric/cancel') {
            return http.Response('', 204);
          }
          return http.Response(
            jsonEncode({
              'templates_stored': 3,
              'template_status': 'ACTIVE',
              'enrolment_status': 'ENROLMENT_COMPLETED',
              'positions_complete': ['front', 'right', 'left'],
              'required_positions': ['front', 'right', 'left'],
            }),
            200,
          );
        });

        final api = BiometricApiClient(
          baseUrlResolver: () async => 'https://face.example.invalid/',
          accessTokenResolver: () async => 'test-jwt-token',
          httpClient: mockClient,
        );
        addTearDown(api.close);

        final session = await api.startSession(BiometricPurpose.enrol);
        expect(session.sessionId, 'sess-1');

        final capture = await api.capture(
          session: session,
          pose: FacePose.front,
          jpegBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        );
        expect(capture.isAccepted, isTrue);

        final complete = await api.complete(session);
        expect(complete.nextStep, 'pending_pin');

        await api.cancel(session);
        final status = await api.getStatus();
        expect(status.templatesStored, 3);

        expect(seenRequests, [
          'POST /biometric/session',
          'POST /biometric/capture',
          'POST /biometric/complete',
          'POST /biometric/cancel',
          'GET /biometric/status',
        ]);
        expect(
          seenAuthHeaders.every((header) => header == 'Bearer test-jwt-token'),
          isTrue,
        );
        expect(seenContentTypes[1], contains('multipart/form-data'));
      },
    );

    test('maps timeout to unreachable message', () async {
      final slowClient = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response('{}', 200);
      });

      final api = BiometricApiClient(
        baseUrlResolver: () async => 'https://face.example.invalid',
        accessTokenResolver: () async => 'token',
        httpClient: slowClient,
        timeout: const Duration(milliseconds: 20),
      );
      addTearDown(api.close);

      expect(
        () => api.startSession(BiometricPurpose.enrol),
        throwsA(
          isA<FaceScanException>().having(
            (e) => e.message,
            'message',
            FaceScanMessages.networkUnreachableMessage,
          ),
        ),
      );
    });
  });
}
