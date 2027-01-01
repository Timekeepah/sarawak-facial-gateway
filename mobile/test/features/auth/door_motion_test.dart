import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/router/door_walk_transition.dart';
import 'package:sfg_mobile/features/auth/presentation/widgets/hero_doorway_widget.dart';

import '../../helpers/fake_tile_provider.dart';

void main() {
  testWidgets(
    'Door motion ON: leaves swing open, dots stagger in once, Create account walks through arches and back reverses shorter',
    (tester) async {
      HeroDoorwayWidget.resetIntroForTest();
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
      // Let splash redirect to Welcome without settling the door intro yet.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      HeroDoorwayPainter readPainter() {
        final paint = tester.widget<CustomPaint>(
          find.byKey(const Key('welcome_hero_doorway')),
        );
        return paint.painter! as HeroDoorwayPainter;
      }

      // Mid-swing (300 ms): leaves partially open, dots not popped yet.
      await tester.pump(const Duration(milliseconds: 300));
      final midSwing = readPainter();
      expect(midSwing.openProgress, greaterThan(0.0));
      expect(midSwing.openProgress, lessThan(1.0));
      expect(midSwing.dotProgresses.every((p) => p == 0.0), isTrue);

      // After swing finishes (950 ms total): leaves open, dots staggered.
      await tester.pump(const Duration(milliseconds: 650));
      final dotsStagger = readPainter();
      expect(dotsStagger.openProgress, closeTo(1.0, 0.001));
      expect(dotsStagger.dotProgresses.first, greaterThan(0.0));
      expect(dotsStagger.dotProgresses.last, 0.0);

      // Finish intro completely.
      await tester.pumpAndSettle();
      final settled = readPainter();
      expect(settled.openProgress, 1.0);
      expect(settled.dotProgresses.every((p) => p == 1.0), isTrue);

      // Create account triggers doorway walk-through overlay mid-transition.
      await tester.tap(find.byKey(const Key('welcome_register_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final overlayFinder = find.byKey(const Key('door_walk_overlay'));
      expect(overlayFinder, findsOneWidget);
      final walkPainter =
          tester.widget<CustomPaint>(overlayFinder).painter!
              as DoorWalkArchesPainter;
      expect(walkPainter.progress, greaterThan(0.0));
      expect(walkPainter.progress, lessThan(1.0));

      await tester.pumpAndSettle();
      expect(find.byKey(const Key('register_back_button')), findsOneWidget);
      expect(find.byKey(const Key('door_walk_overlay')), findsNothing);

      // Back plays reverse walk-through (shorter 420 ms) and does NOT replay leaves.
      await tester.tap(find.byKey(const Key('register_back_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.byKey(const Key('door_walk_overlay')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      final returnedPainter = readPainter();
      expect(returnedPainter.openProgress, 1.0);
      expect(returnedPainter.dotProgresses.every((p) => p == 1.0), isTrue);
    },
  );

  testWidgets(
    'Door motion OFF (disableAnimations: true): Welcome doorway starts open and Register opens immediately without overlay',
    (tester) async {
      HeroDoorwayWidget.resetIntroForTest();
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
        MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 860),
            disableAnimations: true,
          ),
          child: SfgApp(
            dependencies: deps,
            mapTileProvider: FakeTileProvider(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('welcome_hero_doorway')),
                  )
                  .painter!
              as HeroDoorwayPainter;
      expect(painter.openProgress, 1.0);
      expect(painter.dotProgresses.every((p) => p == 1.0), isTrue);

      await tester.tap(find.byKey(const Key('welcome_register_button')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('door_walk_overlay')), findsNothing);
      expect(find.byKey(const Key('register_back_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('register_back_button')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('welcome_register_button')), findsOneWidget);
    },
  );
}
