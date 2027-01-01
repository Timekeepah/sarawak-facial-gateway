import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_motion.dart';

void main() {
  testWidgets(
    'AppMotion.resolve returns original duration when animations enabled',
    (tester) async {
      late Duration resolved;
      late bool reduced;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.reduceMotionOf(context);
              resolved = AppMotion.resolve(
                context,
                AppMotion.doorSwingDuration,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, isFalse);
      expect(resolved, const Duration(milliseconds: 850));
    },
  );

  testWidgets(
    'AppMotion.resolve returns Duration.zero when disableAnimations is true',
    (tester) async {
      late Duration resolved;
      late bool reduced;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = AppMotion.reduceMotionOf(context);
              resolved = AppMotion.resolve(
                context,
                AppMotion.doorSwingDuration,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reduced, isTrue);
      expect(resolved, Duration.zero);
    },
  );
}
