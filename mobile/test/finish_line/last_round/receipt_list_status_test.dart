import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipts_screen.dart';

class _OfflineReceipts extends FakeReceiptRepository {
  @override
  Future<ReceiptLoadResult> loadReceipts({String? userId}) async =>
      ReceiptLoadResult(
        isOffline: true,
        receipts: [
          for (final status in ['failed', 'pending'])
            ReceiptRecord.fromDbRow(
              ReceiptRecord(
                id: status,
                userId: 'A',
                merchantName: 'Demo',
                amountMyr: 9.5,
                type: 'topup',
                reference: 'fixture',
                status: status,
                issuedAt: DateTime.utc(2026),
                isCachedOffline: true,
              ).toDbRow(),
            ),
        ],
      );
}

void main() {
  testWidgets(
    'Finding 3: failed and pending top-ups show their status without credit styling in the receipts list',
    (tester) async {
      final cubit = ReceiptsCubit(receiptRepository: _OfflineReceipts());
      addTearDown(cubit.close);
      await cubit.loadReceipts(userId: 'A');
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ReceiptsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collect both rows before asserting so a failed row cannot mask a pending one.
      final issues = <String>[];
      for (final status in ['failed', 'pending']) {
        final row = find.byKey(Key('receipt_item_$status'));
        expect(row, findsOneWidget);
        final amount = find.descendant(
          of: row,
          matching: find.text('MYR 9.50'),
        );
        expect(amount, findsOneWidget);
        if (tester.widget<Text>(amount).style?.color == AppColors.green) {
          issues.add('$status amount is green');
        }
        final incoming = find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (widget) => widget is SfgIcon && widget.name == 'arrow-in',
          ),
        );
        if (incoming.evaluate().isNotEmpty) {
          issues.add('$status has an incoming arrow');
        }
        final label = find.descendant(
          of: row,
          matching: find.textContaining(
            RegExp('\\b$status\\b', caseSensitive: false),
          ),
        );
        if (label.evaluate().isEmpty) {
          issues.add('$status is missing its status label');
        }
      }
      expect(issues, isEmpty);
    },
  );
}
