import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';

enum CameraInitStatus { ready, permissionDenied, unavailable }

/// Abstraction over the front camera so widget tests run without hardware.
abstract interface class CameraCaptureController {
  CameraInitStatus get status;
  String? get errorMessage;

  Future<CameraInitStatus> initializeFrontCamera();
  Future<Uint8List> takePictureBytes();
  Future<void> openSettings();
  Widget buildPreview();
  Future<void> dispose();
}

/// Real front-camera controller backed by `package:camera`.
///
/// Any temporary photo file emitted by the platform camera API is read into
/// memory and immediately deleted so raw face captures never linger on disk.
class LiveCameraCaptureController implements CameraCaptureController {
  CameraController? _controller;
  CameraInitStatus _status = CameraInitStatus.unavailable;
  String? _errorMessage;

  @override
  CameraInitStatus get status => _status;

  @override
  String? get errorMessage => _errorMessage;

  @override
  Future<CameraInitStatus> initializeFrontCamera() async {
    final permission = await Permission.camera.request();
    if (!permission.isGranted) {
      _status = CameraInitStatus.permissionDenied;
      _errorMessage = 'Camera permission is needed for face enrolment. Open settings to allow it.';
      return _status;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _status = CameraInitStatus.unavailable;
        _errorMessage = 'No camera was found on this device.';
        return _status;
      }
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      await _controller?.dispose();
      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      _controller = controller;
      _status = CameraInitStatus.ready;
      _errorMessage = null;
      return _status;
    } catch (_) {
      _status = CameraInitStatus.unavailable;
      _errorMessage = 'Camera problem. Check camera permission and try again.';
      return _status;
    }
  }

  @override
  Future<Uint8List> takePictureBytes() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw StateError('Camera is not ready.');
    }

    final file = await controller.takePicture();
    try {
      return await file.readAsBytes();
    } finally {
      try {
        final tempFile = File(file.path);
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {
        // Best-effort cleanup of platform temporary capture file.
      }
    }
  }

  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }

  @override
  Widget buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: AppColors.ink,
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: AppColors.white,
            size: 40,
          ),
        ),
      );
    }
    return CameraPreview(controller);
  }

  @override
  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}

/// Deterministic fake camera controller for widget tests and demos.
class FakeCameraCaptureController implements CameraCaptureController {
  FakeCameraCaptureController({
    required this.sampleImageBytes,
    this.initialStatus = CameraInitStatus.ready,
  });

  final Uint8List sampleImageBytes;
  final CameraInitStatus initialStatus;

  CameraInitStatus _status = CameraInitStatus.unavailable;
  bool disposed = false;
  bool openedSettings = false;

  @override
  CameraInitStatus get status => _status;

  @override
  String? get errorMessage => _status == CameraInitStatus.permissionDenied
      ? 'Camera permission is needed for face enrolment. Open settings to allow it.'
      : null;

  @override
  Future<CameraInitStatus> initializeFrontCamera() async {
    _status = initialStatus;
    return _status;
  }

  @override
  Future<Uint8List> takePictureBytes() async => sampleImageBytes;

  @override
  Future<void> openSettings() async {
    openedSettings = true;
  }

  @override
  Widget buildPreview() {
    return const ColoredBox(
      key: Key('fake_camera_preview'),
      color: AppColors.ink,
      child: Center(
        child: Icon(Icons.face_outlined, color: AppColors.white, size: 72),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
