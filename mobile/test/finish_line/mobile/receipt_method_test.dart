import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';

class _Receipts extends FakeReceiptRepository {
  @override
  Future<ReceiptRecord?> getReceiptById(String id, {String? userId}) async =>
      ReceiptRecord(
        id: id,
        reference: 'synthetic',
        merchantName: 'Wallet',
        amountMyr: 10,
        status: 'completed',
        issuedAt: DateTime.utc(2026),
        isCachedOffline: false,
        type: 'topup',
        authMethod: 'app_topup',
      );
}

void main() {
  testWidgets('Lead E: app_topup uses the Top-up method label', (t) async {
    await t.pumpWidget(
      RepositoryProvider<ReceiptRepository>.value(
        value: _Receipts(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ReceiptDetailScreen(receiptId: 'tx'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Method'), findsOneWidget);
    final methodRow = find
        .ancestor(of: find.text('Method'), matching: find.byType(Row))
        .first;
    final values = t
        .widgetList<Text>(
          find.descendant(of: methodRow, matching: find.byType(Text)),
        )
        .map((w) => w.data)
        .toList();
    expect(values, ['Method', 'Top-up']);
  });
}
