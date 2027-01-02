import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/secure_supabase_local_storage.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosks_screen.dart';
import 'package:sfg_mobile/features/notifications/data/local_notification_service.dart';
import 'package:sfg_mobile/features/notifications/data/transaction_notification_poller.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/supabase_receipt_remote_data_source.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/fake_tile_provider.dart';

class _MutableReceiptRepo implements ReceiptRepository {
  List<ReceiptRecord> items = [];

  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async =>
      null;

  @override
  Future<List<ReceiptRecord>> listReceipts({String? userId}) async => items;

  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(receipts: items, isOffline: false);

  @override
  Future<void> syncReceipts({String? userId}) async {}
}

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('Step 5 small fixes', () {
    testWidgets(
      'Item 1: back on Login and Register returns to Welcome instead of closing app',
      (tester) async {
        final deps = AppDependencies.fake(
          const AppConfig(
            supabaseUrl: '',
            supabasePublishableKey: '',
            faceApiBaseUrl: '',
            environment: 'test',
          ),
        );
        addTearDown(deps.dispose);

        await tester.pumpWidget(
          SfgApp(dependencies: deps, mapTileProvider: FakeTileProvider()),
        );
        await tester.pumpAndSettle();

        // Welcome -> Login -> back arrow -> Welcome
        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('login_back_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('login_back_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('welcome_login_button')), findsOneWidget);

        // Welcome -> Login -> system back -> Welcome
        await tester.tap(find.byKey(const Key('welcome_login_button')));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('welcome_login_button')), findsOneWidget);

        // Welcome -> Register -> back arrow -> Welcome
        await tester.tap(find.byKey(const Key('welcome_register_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('register_back_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('register_back_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('welcome_register_button')),
          findsOneWidget,
        );
      },
    );

    test('Item 2: SupabaseReceiptRemoteDataSource reads snapshot fields strictly from transaction rows', () async {
      final requestedUris = <Uri>[];
      final mockHttp = MockClient((request) async {
        requestedUris.add(request.url);
        if (request.url.path.endsWith('/wallets')) {
          return http.Response(
            jsonEncode({'id': 'wallet-main-1'}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/transactions')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'tx-snap-1',
                'wallet_id': 'wallet-main-1',
                'type': 'purchase',
                'status': 'COMPLETED',
                'amount': '14.50',
                'balance_after': '85.50',
                'merchant_name': 'Kuching Cafe',
                'kiosk_id': 'SFG-KIOSK-001',
                'merchant_location': 'Carpenter Street, Kuching',
                'latitude': 1.5582,
                'longitude': 110.3461,
                'auth_method': 'FACE_AND_PIN',
                'reference': 'SFG-SNAP-1',
                'created_at': '2027-01-01T10:00:00Z',
              },
              {
                'id': 'tx-snap-null',
                'wallet_id': 'wallet-main-1',
                'type': 'purchase',
                'status': 'COMPLETED',
                'amount': '9.00',
                'balance_after': '76.50',
                'merchant_name': 'Old Counter',
                'kiosk_id': 'SFG-KIOSK-001',
                'merchant_location': null,
                'latitude': null,
                'longitude': null,
                'auth_method': 'FACE_PIN',
                'reference': 'SFG-SNAP-2',
                'created_at': '2027-01-01T09:00:00Z',
              },
            ]),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '[]',
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = SupabaseClient(
        'https://example.supabase.co',
        'publishable-test-key',
        httpClient: mockHttp,
      );
      addTearDown(client.dispose);

      final remote = SupabaseReceiptRemoteDataSource(client: client);
      final rows = await remote.fetchReceiptsForUser('user-1');

      expect(
        requestedUris.any(
          (u) => u.path.contains('kiosk') || u.path.contains('sfg_list'),
        ),
        isFalse,
      );
      final txUri = requestedUris.firstWhere(
        (u) => u.path.endsWith('/transactions'),
      );
      expect(txUri.queryParameters['wallet_id'], 'eq.wallet-main-1');
      expect(txUri.queryParameters['family_member_id'], 'is.null');

      expect(rows, hasLength(2));
      expect(rows[0].merchantLocation, 'Carpenter Street, Kuching');
      expect(rows[0].latitude, 1.5582);
      expect(rows[0].longitude, 110.3461);
      expect(rows[0].authMethod, 'FACE_AND_PIN');

      // Missing snapshot coordinates stay null (never inferred from kiosk).
      expect(rows[1].merchantLocation, isNull);
      expect(rows[1].latitude, isNull);
      expect(rows[1].longitude, isNull);
      expect(rows[1].authMethod, 'FACE_PIN');

      // Round-trip auth_method through SfgLocalDb v3.
      final db = SfgLocalDb(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await db.replaceReceiptsForUser(
        'user-1',
        rows.map((r) => r.toDbRow()).toList(growable: false),
      );
      final cached = await db.getReceiptsForUser('user-1');
      final restored = cached.map(ReceiptRecord.fromDbRow).toList();
      expect(restored.first.authMethod, 'FACE_AND_PIN');
    });

    test('Item 3: TransactionNotificationPoller alerts only for COMPLETED transactions and notifies once pending completes', () async {
      final repo = _MutableReceiptRepo()
        ..items = [
          ReceiptRecord(
            id: 'old-1',
            reference: 'REF-0',
            type: 'purchase',
            merchantName: 'Old Kiosk',
            amountMyr: 5.00,
            status: 'COMPLETED',
            issuedAt: DateTime(2027, 1, 1, 8, 0),
            isCachedOffline: true,
          ),
        ];
      final notifications = FakeLocalNotificationService();
      final poller = TransactionNotificationPoller(
        receiptRepository: repo,
        notificationService: notifications,
      );
      addTearDown(poller.stop);

      await poller.start(userId: 'user-1');
      repo.items = [
        ...repo.items,
        ReceiptRecord(
          id: 'tx-pending',
          reference: 'REF-P',
          type: 'purchase',
          merchantName: 'Pending Kiosk',
          amountMyr: 10.00,
          status: 'PENDING',
          issuedAt: DateTime(2027, 1, 1, 9, 0),
          isCachedOffline: true,
        ),
        ReceiptRecord(
          id: 'tx-failed',
          reference: 'REF-F',
          type: 'purchase',
          merchantName: 'Failed Kiosk',
          amountMyr: 12.00,
          status: 'FAILED',
          issuedAt: DateTime(2027, 1, 1, 9, 1),
          isCachedOffline: true,
        ),
        ReceiptRecord(
          id: 'tx-topup-cancelled',
          reference: 'REF-C',
          type: 'topup',
          merchantName: 'Wallet Top-Up',
          amountMyr: 50.00,
          status: 'CANCELLED',
          issuedAt: DateTime(2027, 1, 1, 9, 2),
          isCachedOffline: true,
        ),
      ];

      await poller.pollNow(userId: 'user-1');
      expect(notifications.shown, isEmpty);

      // Once the pending payment transitions to COMPLETED, notify on next poll.
      repo.items = [
        repo.items.first,
        ReceiptRecord(
          id: 'tx-pending',
          reference: 'REF-P',
          type: 'purchase',
          merchantName: 'Pending Kiosk',
          amountMyr: 10.00,
          status: 'COMPLETED',
          issuedAt: DateTime(2027, 1, 1, 9, 0),
          isCachedOffline: true,
        ),
        ReceiptRecord(
          id: 'tx-ok',
          reference: 'REF-OK',
          type: 'topup',
          merchantName: 'Wallet Top-Up',
          amountMyr: 20.00,
          status: 'COMPLETED',
          issuedAt: DateTime(2027, 1, 1, 9, 5),
          isCachedOffline: true,
        ),
      ];

      await poller.pollNow(userId: 'user-1');
      expect(notifications.shown, hasLength(2));
      expect(
        notifications.shown[0].body,
        'Payment of MYR 10.00 at Pending Kiosk',
      );
      expect(notifications.shown[1].body, 'Wallet topped up');
    });

    test('Item 4: SecureSupabaseLocalStorage persists Supabase sessions in FlutterSecureStorage', () async {
      final store = <String, String>{};
      final mockStorage = _MockSecureStorage();
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((inv) async => store[inv.namedArguments[#key] as String]);
      when(
        () => mockStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((inv) async {
        store[inv.namedArguments[#key] as String] =
            inv.namedArguments[#value] as String;
      });
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((inv) async {
            store.remove(inv.namedArguments[#key] as String);
          });

      final localStorage = SecureSupabaseLocalStorage(storage: mockStorage);
      await localStorage.initialize();
      expect(await localStorage.hasAccessToken(), isFalse);
      expect(await localStorage.accessToken(), isNull);

      await localStorage.persistSession('{"access_token":"tok-123"}');
      expect(await localStorage.hasAccessToken(), isTrue);
      expect(await localStorage.accessToken(), '{"access_token":"tok-123"}');

      await localStorage.removePersistedSession();
      expect(await localStorage.hasAccessToken(), isFalse);
      expect(await localStorage.accessToken(), isNull);
    });

    testWidgets(
      'Item 5: Kiosks and ReceiptDetail maps display OpenStreetMap attribution',
      (tester) async {
        final receiptRepo = FakeReceiptRepository();
        final kioskCubit = KioskCubit(
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(),
        );
        final receiptsCubit = ReceiptsCubit(receiptRepository: receiptRepo);
        addTearDown(() {
          kioskCubit.close();
          receiptsCubit.close();
        });
        await kioskCubit.loadKiosks();
        await receiptsCubit.loadReceipts();

        await tester.pumpWidget(
          BlocProvider<KioskCubit>.value(
            value: kioskCubit,
            child: MaterialApp(
              theme: AppTheme.light,
              home: KiosksScreen(tileProvider: FakeTileProvider()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

        await tester.pumpWidget(
          RepositoryProvider<ReceiptRepository>.value(
            value: receiptRepo,
            child: BlocProvider<ReceiptsCubit>.value(
              value: receiptsCubit,
              child: MaterialApp(
                theme: AppTheme.light,
                home: ReceiptDetailScreen(
                  receiptId: 'rcp-001',
                  tileProvider: FakeTileProvider(),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      },
    );

    test('Item 6: Inter OFL licence file and all app-mark Android launcher icons exist with exact sizes', () {
      final ofl = File('assets/fonts/OFL.txt');
      expect(ofl.existsSync(), isTrue);
      final text = ofl.readAsStringSync();
      expect(text, contains('SIL OPEN FONT LICENSE'));
      expect(text, contains('The Inter Project Authors'));

      const expectedSizes = <String, int>{
        'mipmap-mdpi': 48,
        'mipmap-hdpi': 72,
        'mipmap-xhdpi': 96,
        'mipmap-xxhdpi': 144,
        'mipmap-xxxhdpi': 192,
      };
      for (final entry in expectedSizes.entries) {
        final file = File(
          'android/app/src/main/res/${entry.key}/ic_launcher.png',
        );
        expect(file.existsSync(), isTrue, reason: '${file.path} missing');
        final bytes = Uint8List.fromList(file.readAsBytesSync());
        final decoded = img.decodePng(bytes);
        expect(decoded, isNotNull, reason: '${file.path} invalid PNG');
        expect(decoded!.width, entry.value);
        expect(decoded.height, entry.value);
      }
    });
  });
}
