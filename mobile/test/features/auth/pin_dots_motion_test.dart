import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:sfg_mobile/features/auth/presentation/set_pin_screen.dart';

Future<void> _tapDigit(WidgetTester tester, String digit) async {
  final key = find.byKey(Key('pin_key_$digit'));
  await tester.ensureVisible(key);
  await tester.tap(key);
  await tester.pump();
}

void main() {
  testWidgets(
    'PIN dots motion ON: dot pops on entry, wave runs at 6 digits, and mismatch triggers sideways shake',
    (tester) async {
      final repo = FakeAuthRepository();
      final bloc = AuthBloc(authRepository: repo);
      addTearDown(() {
        bloc.close();
        repo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: bloc,
          child: MaterialApp(theme: AppTheme.light, home: const SetPinScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Digit 1 pops dot 0 (scale != 1.0 mid-animation).
      await _tapDigit(tester, '1');
      await tester.pump(const Duration(milliseconds: 140));
      final dotScale = tester.widget<Transform>(
        find.byKey(const Key('pin_dot_scale_0')),
      );
      expect(dotScale.transform.storage[0], isNot(equals(1.0)));

      await tester.pumpAndSettle();
      final dotSettled = tester.widget<Transform>(
        find.byKey(const Key('pin_dot_scale_0')),
      );
      expect(dotSettled.transform.storage[0], closeTo(1.0, 0.001));

      // Enter remaining 5 digits -> wave lifts dots vertically.
      for (final d in ['2', '3', '4', '5', '6']) {
        await _tapDigit(tester, d);
      }
      await tester.pump(const Duration(milliseconds: 220));
      final lifted = List.generate(6, (i) {
        final t = tester.widget<Transform>(
          find.byKey(Key('pin_dot_transform_$i')),
        );
        return t.transform.storage[13]; // translationY
      });
      expect(lifted.any((dy) => dy < -0.5), isTrue);

      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        final t = tester.widget<Transform>(
          find.byKey(Key('pin_dot_transform_$i')),
        );
        expect(t.transform.storage[13], closeTo(0.0, 0.001));
      }

      // Advance to confirm step and enter a mismatching PIN.
      final submitBtn = find.byKey(const Key('set_pin_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      for (final d in ['6', '5', '4', '3', '2', '1']) {
        await _tapDigit(tester, d);
      }
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));

      expect(find.text('The PIN confirmation does not match.'), findsOneWidget);
      final shake = tester.widget<Transform>(
        find.byKey(const Key('pin_dots_shake_transform')),
      );
      expect(shake.transform.storage[12].abs(), greaterThan(0.5));

      await tester.pumpAndSettle();
      final shakeDone = tester.widget<Transform>(
        find.byKey(const Key('pin_dots_shake_transform')),
      );
      expect(shakeDone.transform.storage[12], closeTo(0.0, 0.001));
    },
  );

  testWidgets(
    'PIN dots motion OFF (disableAnimations: true): no pop, wave, or shake offsets on next frame',
    (tester) async {
      final repo = FakeAuthRepository();
      final bloc = AuthBloc(authRepository: repo);
      addTearDown(() {
        bloc.close();
        repo.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const SetPinScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await _tapDigit(tester, d);
      }
      await tester.pump();
      expect(
        tester
            .widget<Transform>(find.byKey(const Key('pin_dot_scale_0')))
            .transform
            .storage[0],
        1.0,
      );
      expect(
        tester
            .widget<Transform>(find.byKey(const Key('pin_dot_transform_2')))
            .transform
            .storage[13],
        0.0,
      );

      final submitBtn = find.byKey(const Key('set_pin_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      for (final d in ['0', '0', '0', '0', '0', '0']) {
        await _tapDigit(tester, d);
      }
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      expect(find.text('The PIN confirmation does not match.'), findsOneWidget);
      expect(
        tester
            .widget<Transform>(
              find.byKey(const Key('pin_dots_shake_transform')),
            )
            .transform
            .storage[12],
        0.0,
      );
    },
  );
}
