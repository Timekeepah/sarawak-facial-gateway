import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as net;
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sdk;

http.Response ok(http.Request req, Object data) => http.Response(
  jsonEncode(data),
  200,
  request: req,
  headers: {'content-type': 'application/json'},
);
sdk.SupabaseClient client(Future<http.Response> Function(http.Request) handle) {
  final c = sdk.SupabaseClient(
    'https://fixture.invalid',
    'fixture',
    httpClient: net.MockClient(handle),
  );
  addTearDown(c.dispose);
  return c;
}

String session(String id) => jsonEncode({
  'access_token': 'fixture',
  'token_type': 'bearer',
  'user': {
    'id': id,
    'aud': 'authenticated',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
  },
});
SfgLocalDb tempdb() {
  final d = SfgLocalDb(
    databaseFactory: databaseFactoryFfi,
    databasePath: inMemoryDatabasePath,
  );
  addTearDown(d.close);
  return d;
}

Future<Directory> dir() async {
  final d = await Directory.systemTemp.createTemp('sfgchecks');
  addTearDown(() => d.delete(recursive: true));
  return d;
}

ReceiptRecord receipt(String owner, {String? id}) => ReceiptRecord(
  id: id ?? owner,
  userId: owner,
  reference: 'synthetic',
  merchantName: 'Demo',
  amountMyr: 1,
  issuedAt: DateTime.utc(2026),
  status: 'completed',
  type: 'purchase',
  isCachedOffline: false,
);
