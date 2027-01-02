import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/receipts/data/fake_receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/receipt_detail_screen.dart';
import 'package:sfg_mobile/features/receipts/presentation/widgets/receipt_print_reveal.dart';

import '../../helpers/fake_tile_provider.dart';

class _BuildCounter extends StatelessWidget {
  const _BuildCounter({required this.onBuild});

  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return const SizedBox(width: 240, height: 320);
  }
}

void main() {
  testWidgets(
    'Receipt print motion ON: steps top-down, builds child once, and tap finishes immediately',
    (tester) async {
      var buildCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ReceiptPrintReveal(
              child: _BuildCounter(onBuild: () => buildCount++),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final alignFinder = find.byKey(const Key('receipt_print_align'));
      final early = tester.widget<Align>(alignFinder).heightFactor!;
      expect(early, greaterThan(0.0));
      expect(early, lessThan(1.0));

      await tester.pump(const Duration(milliseconds: 300));
      final mid = tester.widget<Align>(alignFinder).heightFactor!;
      expect(mid, greaterThan(early));
      expect(mid, lessThan(1.0));
      expect(buildCount, 1);

      // Tap finishes immediately without rebuilding child.
      await tester.tap(find.byKey(const Key('receipt_print_tap_target')));
      await tester.pump();
      expect(tester.widget<Align>(alignFinder).heightFactor, 1.0);
      expect(buildCount, 1);

      // Also verify full ReceiptDetailScreen renders cleanly with FakeTileProvider.
      final repo = FakeReceiptRepository();
      await tester.pumpWidget(
        RepositoryProvider<ReceiptRepository>.value(
          value: repo,
          child: MaterialApp(
            theme: AppTheme.light,
            home: ReceiptDetailScreen(
              receiptId: 'rcp-001',
              tileProvider: FakeTileProvider(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<Align>(alignFinder).heightFactor, lessThan(1.0));
      await tester.tap(find.byKey(const Key('receipt_print_tap_target')));
      await tester.pump();
      expect(tester.widget<Align>(alignFinder).heightFactor, 1.0);
      expect(find.byKey(const Key('sfg_map_pin')), findsOneWidget);
    },
  );

  testWidgets(
    'Receipt print motion OFF (disableAnimations: true): shows full receipt immediately with single build',
    (tester) async {
      var buildCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: ReceiptPrintReveal(
              child: _BuildCounter(onBuild: () => buildCount++),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .widget<Align>(find.byKey(const Key('receipt_print_align')))
            .heightFactor,
        1.0,
      );
      expect(buildCount, 1);
    },
  );
}
