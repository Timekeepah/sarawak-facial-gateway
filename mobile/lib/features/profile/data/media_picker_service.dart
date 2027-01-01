import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';

enum AvatarMediaSource { camera, gallery }

abstract interface class MediaPickerService {
  Future<Uint8List?> pickImageBytes(AvatarMediaSource source);
  Future<void> openSettings();
}

/// Live camera/gallery picker backed by `image_picker`.
class ImagePickerMediaService implements MediaPickerService {
  ImagePickerMediaService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pickImageBytes(AvatarMediaSource source) async {
    if (source == AvatarMediaSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        throw const AppFailure(
          'Camera permission is denied. Open settings to allow camera access.',
          code: 'camera_permission_denied',
        );
      }
    }

    final file = await _picker.pickImage(
      source: source == AvatarMediaSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 90,
    );
    if (file == null) {
      return null;
    }
    return file.readAsBytes();
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}

/// Deterministic fake picker for widget tests.
class FakeMediaPickerService implements MediaPickerService {
  FakeMediaPickerService({this.nextBytes});

  Uint8List? nextBytes;
  AvatarMediaSource? lastSource;

  @override
  Future<Uint8List?> pickImageBytes(AvatarMediaSource source) async {
    lastSource = source;
    return nextBytes;
  }

  @override
  Future<void> openSettings() async {}
}
