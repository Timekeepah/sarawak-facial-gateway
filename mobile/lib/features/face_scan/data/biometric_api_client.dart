import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

/// HTTP client for `/biometric/*` endpoints on the trusted face service.
///
/// Never calls simulator endpoints and never attaches simulation headers.
class BiometricApiClient {
  BiometricApiClient({
    required this._baseUrlResolver,
    required this._accessTokenResolver,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 10),
  }) : _httpClient = httpClient ?? http.Client();

  final Future<String> Function() _baseUrlResolver;
  final Future<String?> Function() _accessTokenResolver;
  final http.Client _httpClient;
  final Duration timeout;

  Future<BiometricSession> startSession(BiometricPurpose purpose) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/biometric/session',
      body: {'purpose': purpose.apiValue},
    );
    return BiometricSession.fromJson(json, defaultPurpose: purpose);
  }

  Future<BiometricCaptureResult> capture({
    required BiometricSession session,
    required FacePose pose,
    required Uint8List jpegBytes,
  }) async {
    final uri = await _buildUri('/biometric/capture');
    final token = await _requireToken();

    final request = http.MultipartRequest('POST', uri)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['session_id'] = session.sessionId
      ..fields['nonce'] = session.nonce
      ..fields['pose'] = pose.id
      ..files.add(
        http.MultipartFile.fromBytes(
          'frame',
          jpegBytes,
          filename: 'capture.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

    final http.Response response;
    try {
      final streamed = await _httpClient.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw FaceScanException(FaceScanMessages.unreachable(isTimeout: true));
    } on SocketException {
      throw FaceScanException(FaceScanMessages.unreachable());
    } on http.ClientException {
      throw FaceScanException(FaceScanMessages.unreachable());
    }

    if (response.statusCode >= 300 && response.statusCode < 400) {
      throw const FaceScanException(
        FaceScanFeedback(
          code: 'redirect_blocked',
          message:
              'Unexpected redirect from face service. Please try again later.',
        ),
      );
    }

    final json = _parseJsonBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FaceScanException(
        FaceScanMessages.fromHttpError(
          statusCode: response.statusCode,
          errorCode: json['error'] as String?,
          serverMessage: json['message'] as String?,
        ),
      );
    }
    return BiometricCaptureResult.fromJson(json);
  }

  Future<BiometricCompleteResult> complete(BiometricSession session) async {
    final json = await _sendJson(
      method: 'POST',
      path: '/biometric/complete',
      body: {'session_id': session.sessionId},
    );
    return BiometricCompleteResult.fromJson(json);
  }

  Future<void> cancel(BiometricSession session) async {
    try {
      await _sendJson(
        method: 'POST',
        path: '/biometric/cancel',
        body: {'session_id': session.sessionId},
        allowNoContent: true,
      );
    } catch (_) {
      // Cancelling on back-out is best-effort so navigation is never blocked.
    }
  }

  Future<BiometricStatusResult> getStatus() async {
    final json = await _sendJson(method: 'GET', path: '/biometric/status');
    return BiometricStatusResult.fromJson(json);
  }

  Future<Map<String, Object?>> _sendJson({
    required String method,
    required String path,
    Map<String, Object?>? body,
    bool allowNoContent = false,
  }) async {
    final uri = await _buildUri(path);
    final token = await _requireToken();
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      final streamed = await _httpClient.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw FaceScanException(FaceScanMessages.unreachable(isTimeout: true));
    } on SocketException {
      throw FaceScanException(FaceScanMessages.unreachable());
    } on http.ClientException {
      throw FaceScanException(FaceScanMessages.unreachable());
    }

    if (response.statusCode >= 300 && response.statusCode < 400) {
      throw const FaceScanException(
        FaceScanFeedback(
          code: 'redirect_blocked',
          message:
              'Unexpected redirect from face service. Please try again later.',
        ),
      );
    }

    if (response.statusCode == 204 && allowNoContent) {
      return const {};
    }

    final json = _parseJsonBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FaceScanException(
        FaceScanMessages.fromHttpError(
          statusCode: response.statusCode,
          errorCode: json['error'] as String?,
          serverMessage: json['message'] as String?,
        ),
      );
    }
    return json;
  }

  Future<Uri> _buildUri(String path) async {
    final rawBase = (await _baseUrlResolver()).trim();
    if (rawBase.isEmpty) {
      throw FaceScanException(FaceScanMessages.unreachable());
    }
    final normalized = rawBase.endsWith('/')
        ? rawBase.substring(0, rawBase.length - 1)
        : rawBase;
    final parsed = Uri.tryParse('$normalized$path');
    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty ||
        (parsed.hasPort && parsed.port != 443)) {
      throw FaceScanException(FaceScanMessages.unreachable());
    }
    return parsed;
  }

  Future<String> _requireToken() async {
    final token = await _accessTokenResolver();
    if (token == null || token.trim().isEmpty) {
      throw FaceScanException(
        FaceScanMessages.fromHttpError(
          statusCode: 401,
          errorCode: 'authentication_required',
        ),
      );
    }
    return token;
  }

  Map<String, Object?> _parseJsonBody(String body) {
    if (body.trim().isEmpty) {
      return const {};
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // Non-JSON bodies fall back cleanly to HTTP status mapping.
    }
    return const {};
  }

  void close() {
    _httpClient.close();
  }
}
