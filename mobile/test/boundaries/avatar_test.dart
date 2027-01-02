import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  // Finding 5
  test('an image picked by A must not upload after switching to B', () async {
    final picker = Picker(),
        repo = Profiles(),
        delayed = Completer<Uint8List?>();
    final bytes = Uint8List.fromList([1, 2, 3]);
    when(() => picker.pickImageBytes(AvatarMediaSource.gallery))
        .thenAnswer((_) => delayed.future);
    when(() => repo.getProfile(userId: 'A'))
        .thenAnswer((_) async => profile('A'));
    when(() => repo.getProfile(userId: 'B'))
        .thenAnswer((_) async => profile('B'));
    final c = ProfileCubit(profileRepository: repo, mediaPickerService: picker);
    addTearDown(c.close);
    await c.loadProfile(userId: 'A');
    final pending = c.pickAndUploadAvatar(AvatarMediaSource.gallery);
    c.clear();
    await c.loadProfile(userId: 'B');
    expect(c.state.profile!.userId, 'B');
    delayed.complete(bytes);
    await pending;
    verifyNever(() => repo.uploadAvatarBytes(rawBytes: bytes));
  });
}
