import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/app/router/door_walk_transition.dart';

class RouteData extends Mock implements GoRouterState {}

class Track extends AlwaysStoppedAnimation<double> {
  Track() : super(0.5);
  final subscribers = <AnimationStatusListener>{};
  @override
  void addStatusListener(AnimationStatusListener listener) {
    subscribers.add(listener);
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    subscribers.remove(listener);
  }
}

void main() {
  testWidgets(
    'Finding 7: rebuilding the same door transition should not accumulate listeners',
    (t) async {
      final route = RouteData();
      when(() => route.pageKey).thenReturn(const ValueKey('review'));
      final animation = Track();
      for (int frame = 0; frame < 10; frame++) {
        await t.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) {
                const child = SizedBox();
                final page = buildDoorWalkRegisterPage(
                  context: ctx,
                  state: route,
                  child: child,
                );
                return page.transitionsBuilder(
                  ctx,
                  animation,
                  kAlwaysDismissedAnimation,
                  child,
                );
              },
            ),
          ),
        );
      }
      await t.pumpWidget(const SizedBox());
      expect(
        animation.subscribers.length,
        0,
        reason:
            'Status listeners retained on the parent animation after removal.',
      );
    },
  );
}
