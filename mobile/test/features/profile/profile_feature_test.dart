import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/fake_profile_repository.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';
import 'package:sfg_mobile/features/profile/presentation/change_pin_screen.dart';

Uint8List _bigImagePng() {
  final image = img.Image(width: 1200, height: 900);
  img.fill(image, color: img.ColorRgb8(234, 88, 12));
  return Uint8List.fromList(img.encodePng(image));
}

class _CountingProfileRepository extends FakeProfileRepository {
  int changePinCalls = 0;

  @override
  Future<void> changePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirm,
  }) async {
    changePinCalls++;
    return super.changePin(
      currentPin: currentPin,
      newPin: newPin,
      newPinConfirm: newPinConfirm,
    );
  }
}

void main() {
  group('F6 profile edit and avatar upload', () {
    test('resizes avatar to 512px JPEG under avatars/<id>/avatar.jpg and persists name + picture', () async {
      final repo = FakeProfileRepository();
      final picker = FakeMediaPickerService(nextBytes: _bigImagePng());
      final cubit = ProfileCubit(
        profileRepository: repo,
        mediaPickerService: picker,
      );
      addTearDown(cubit.close);

      await cubit.loadProfile(userId: 'user-42');
      await cubit.updateDisplayName('Updated Citizen', userId: 'user-42');
      await cubit.pickAndUploadAvatar(
        AvatarMediaSource.gallery,
        userId: 'user-42',
      );

      final stored = repo.storageObjects['avatars/user-42/avatar.jpg'];
      expect(stored, isNotNull);
      expect(stored!.length, lessThanOrEqualTo(2 * 1024 * 1024));
      final decoded = img.decodeJpg(stored);
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(512));

      // Reload as if signing back in on another session.
      final reloaded = await repo.getProfile(userId: 'user-42');
      expect(reloaded.displayName, 'Updated Citizen');
      expect(reloaded.avatarPath, 'user-42/avatar.jpg');
      expect(reloaded.avatarBytes, isNotNull);
    });

    test('rejects invalid display name length', () async {
      final repo = FakeProfileRepository();
      final cubit = ProfileCubit(profileRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadProfile();
      await cubit.updateDisplayName('A');
      expect(cubit.state.errorMessage, isNotNull);
    });

    testWidgets(
      'ChangePinScreen blocks empty current PIN or empty confirmation before calling repository',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _CountingProfileRepository();
        await tester.pumpWidget(
          RepositoryProvider<ProfileRepository>.value(
            value: repo,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ChangePinScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Empty current PIN.
        await tester.enterText(
          find.byKey(const Key('change_pin_new_field')),
          '482917',
        );
        await tester.enterText(
          find.byKey(const Key('change_pin_confirm_field')),
          '482917',
        );
        await tester.tap(find.byKey(const Key('change_pin_submit_button')));
        await tester.pumpAndSettle();
        expect(repo.changePinCalls, 0);
        expect(find.byKey(const Key('change_pin_error_text')), findsOneWidget);

        // Filled current PIN, empty confirmation.
        await tester.enterText(
          find.byKey(const Key('change_pin_current_field')),
          '135790',
        );
        await tester.enterText(
          find.byKey(const Key('change_pin_confirm_field')),
          '',
        );
        await tester.tap(find.byKey(const Key('change_pin_submit_button')));
        await tester.pumpAndSettle();
        expect(repo.changePinCalls, 0);
        expect(find.text('Confirm your new six-digit PIN.'), findsOneWidget);

        // Valid input calls repository once.
        await tester.enterText(
          find.byKey(const Key('change_pin_confirm_field')),
          '482917',
        );
        await tester.tap(find.byKey(const Key('change_pin_submit_button')));
        await tester.pumpAndSettle();
        expect(repo.changePinCalls, 1);
      },
    );
  });
}
