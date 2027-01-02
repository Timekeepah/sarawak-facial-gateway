import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';

import '../../helpers/fake_tile_provider.dart';

class Receipts extends FakeReceiptRepository {
  final pending = Completer<ReceiptRecord?>();
  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) =>
      pending.future;
}

void main() {
  for (final off in [true, false]) {
    for (final status in ['pending', 'failed']) {
      testWidgets(
        'Finding 3: $status receipt must not claim payment with disableAnimations=$off',
        (t) async {
          final r = Receipts();
          await t.pumpWidget(
            RepositoryProvider<ReceiptRepository>.value(
              value: r,
              child: MaterialApp(
                theme: AppTheme.light,
                builder: (ctx, w) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(disableAnimations: off),
                  child: w!,
                ),
                home: ReceiptDetailScreen(
                  receiptId: 'X',
                  tileProvider: FakeTileProvider(),
                ),
              ),
            ),
          );
          await t.pump(const Duration(seconds: 2));
          expect(find.text('Demo'), findsNothing);
          r.pending.complete(
            ReceiptRecord(
              id: 'X',
              reference: 'receipt-x',
              merchantName: 'Demo',
              amountMyr: 20,
              status: status,
              issuedAt: DateTime.utc(2027),
              latitude: 1.2,
              longitude: 110.3,
              isCachedOffline: false,
            ),
          );
          await t.pump();
          await t.pump();
          await t.pumpAndSettle();
          expect(
            find.textContaining(RegExp(status, caseSensitive: false)),
            findsOneWidget,
          );
          final ticks = find
              .byWidgetPredicate(
                (w) => w is SfgIcon && w.name == 'check-circle',
              )
              .evaluate()
              .length;
          final paid = find.textContaining('Paid here').evaluate().length;
          expect(
            [ticks, paid],
            [0, 0],
            reason: 'Success checks and Paid here are reserved for completed payments.',
          );
        },
      );
    }
  }
}
