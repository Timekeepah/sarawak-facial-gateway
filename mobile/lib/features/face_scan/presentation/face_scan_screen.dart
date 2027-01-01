import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_state.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';

class FaceScanScreen extends StatefulWidget {
  const FaceScanScreen({
    super.key,
    required this.purpose,
    required this.onCompleted,
    this.onCancel,
    this.onSessionExpired,
    this.cameraControllerFactory,
  });

  final BiometricPurpose purpose;
  final VoidCallback onCompleted;
  final VoidCallback? onCancel;
  final VoidCallback? onSessionExpired;
  final CameraCaptureController Function()? cameraControllerFactory;

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen> {
  late final CameraCaptureController _camera;
  late final FaceScanBloc _bloc;
  bool _cameraInitialized = false;
  bool _initializingCamera = false;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _camera =
        widget.cameraControllerFactory?.call() ?? LiveCameraCaptureController();
    _bloc = FaceScanBloc(
      repository: context.read<FaceEnrolmentRepository>(),
      purpose: widget.purpose,
    );
  }

  @override
  void dispose() {
    unawaited(_camera.dispose());
    unawaited(_bloc.close());
    super.dispose();
  }

  Future<void> _ensureCameraReady() async {
    if (_cameraInitialized || _initializingCamera) {
      return;
    }
    setState(() {
      _initializingCamera = true;
      _cameraError = null;
    });
    final status = await _camera.initializeFrontCamera();
    if (!mounted) {
      return;
    }
    setState(() {
      _initializingCamera = false;
      _cameraInitialized = status == CameraInitStatus.ready;
      _cameraError = status == CameraInitStatus.ready
          ? null
          : (_camera.errorMessage ?? FaceScanMessages.byCode['CAMERA_ERROR']);
    });
  }

  Future<void> _capturePose() async {
    if (!_cameraInitialized) {
      await _ensureCameraReady();
      if (!_cameraInitialized) {
        return;
      }
    }
    try {
      final bytes = await _camera.takePictureBytes();
      if (!mounted) {
        return;
      }
      _bloc.add(FaceScanFrameCaptured(rawImageBytes: bytes));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _cameraError = FaceScanMessages.byCode['CAMERA_ERROR'];
      });
    }
  }

  void _handleCancel() {
    _bloc.add(const FaceScanCancelled());
    widget.onCancel?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return BlocProvider<FaceScanBloc>.value(
      value: _bloc,
      child: PopScope(
        canPop: widget.onCancel == null,
        onPopInvokedWithResult: (didPop, _) {
          if (_bloc.state.session != null &&
              _bloc.state.stage != FaceScanStage.completed) {
            _bloc.add(const FaceScanCancelled());
          }
          if (!didPop) {
            widget.onCancel?.call();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('face_scan_back_button'),
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: _handleCancel,
            ),
            title: Text(
              widget.purpose == BiometricPurpose.reenrol
                  ? 'Re-enrol face'
                  : 'Face enrolment',
            ),
          ),
          body: BlocConsumer<FaceScanBloc, FaceScanState>(
            listener: (context, state) {
              if (state.stage == FaceScanStage.capturing &&
                  !_cameraInitialized &&
                  !_initializingCamera) {
                unawaited(_ensureCameraReady());
              }
              if (state.stage == FaceScanStage.completed) {
                widget.onCompleted();
              }
              if (state.requiresSignIn) {
                widget.onSessionExpired?.call();
              }
            },
            builder: (context, state) {
              return SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: tokens.maxContentWidth,
                    ),
                    child: switch (state.stage) {
                      FaceScanStage.consent => _ConsentView(
                        tokens: tokens,
                        accepted: state.consentAccepted,
                        feedbackMessage: state.feedbackMessage,
                        onToggle: (value) =>
                            _bloc.add(FaceScanConsentToggled(accepted: value)),
                        onStart: () =>
                            _bloc.add(FaceScanStarted(purpose: widget.purpose)),
                      ),
                      FaceScanStage.starting => const _CenteredStatus(
                        message: 'Starting secure face session…',
                      ),
                      FaceScanStage.completing => const _CenteredStatus(
                        message: 'Securing encrypted face template…',
                      ),
                      FaceScanStage.completed => const _CenteredStatus(
                        message: 'Face enrolment complete.',
                      ),
                      FaceScanStage.error => _ErrorView(
                        tokens: tokens,
                        message:
                            state.feedbackMessage ??
                            FaceScanMessages.serviceUnavailableMessage,
                        requiresSignIn: state.requiresSignIn,
                        onRetry: state.requiresSignIn
                            ? (widget.onSessionExpired ?? _handleCancel)
                            : () => _bloc.add(const FaceScanRestartRequested()),
                      ),
                      FaceScanStage.capturing ||
                      FaceScanStage.uploading ||
                      FaceScanStage.readyToComplete => _CaptureView(
                        tokens: tokens,
                        state: state,
                        camera: _camera,
                        cameraInitialized: _cameraInitialized,
                        initializingCamera: _initializingCamera,
                        cameraError: _cameraError,
                        onCapture: _capturePose,
                        onOpenSettings: _camera.openSettings,
                        onComplete: () => _bloc.add(const FaceScanCompleted()),
                        onRetryCamera: _ensureCameraReady,
                      ),
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConsentView extends StatelessWidget {
  const _ConsentView({
    required this.tokens,
    required this.accepted,
    required this.feedbackMessage,
    required this.onToggle,
    required this.onStart,
  });

  final AppTokens tokens;
  final bool accepted;
  final String? feedbackMessage;
  final ValueChanged<bool> onToggle;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.all(tokens.spaceXl),
      children: [
        Container(
          padding: EdgeInsets.all(tokens.spaceXl),
          decoration: BoxDecoration(
            color: AppColors.orange50,
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            border: Border.all(color: AppColors.orange100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: AppColors.orange800,
                size: 32,
              ),
              SizedBox(height: tokens.spaceMd),
              Text(
                'Before we open your camera',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(height: tokens.spaceSm),
              const Text(
                FaceScanMessages.consentText,
                key: Key('face_scan_consent_text'),
                style: TextStyle(
                  color: AppColors.ink,
                  height: 1.5,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: tokens.spaceLg),
        Card(
          child: CheckboxListTile(
            key: const Key('face_scan_consent_checkbox'),
            value: accepted,
            onChanged: (value) => onToggle(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'I understand and agree to create an encrypted face template.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (feedbackMessage != null) ...[
          SizedBox(height: tokens.spaceMd),
          _GuidanceBanner(message: feedbackMessage!, tokens: tokens),
        ],
        SizedBox(height: tokens.spaceXl),
        FilledButton(
          key: const Key('face_scan_consent_continue'),
          onPressed: accepted ? onStart : null,
          child: const Text('Agree and open camera'),
        ),
      ],
    );
  }
}

class _CaptureView extends StatelessWidget {
  const _CaptureView({
    required this.tokens,
    required this.state,
    required this.camera,
    required this.cameraInitialized,
    required this.initializingCamera,
    required this.cameraError,
    required this.onCapture,
    required this.onOpenSettings,
    required this.onComplete,
    required this.onRetryCamera,
  });

  final AppTokens tokens;
  final FaceScanState state;
  final CameraCaptureController camera;
  final bool cameraInitialized;
  final bool initializingCamera;
  final String? cameraError;
  final VoidCallback onCapture;
  final Future<void> Function() onOpenSettings;
  final VoidCallback onComplete;
  final VoidCallback onRetryCamera;

  @override
  Widget build(BuildContext context) {
    final pose = state.currentPose;
    final isUploading = state.stage == FaceScanStage.uploading;
    final isReadyToComplete = state.stage == FaceScanStage.readyToComplete;

    return ListView(
      padding: EdgeInsets.all(tokens.spaceLg),
      children: [
        Wrap(
          spacing: tokens.spaceSm,
          runSpacing: tokens.spaceSm,
          children: [
            for (final item in FacePose.requiredOrder)
              _PoseStatusChip(
                pose: item,
                accepted: state.acceptedPoses.contains(item.id),
                active: !isReadyToComplete && item == pose,
              ),
          ],
        ),
        SizedBox(height: tokens.spaceMd),
        Text(
          isReadyToComplete ? 'All 3 positions accepted' : pose.label,
          key: const Key('face_scan_pose_title'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        SizedBox(height: tokens.spaceXs),
        Text(
          isReadyToComplete
              ? 'Finish below to seal and save your encrypted template.'
              : pose.instruction,
          key: const Key('face_scan_pose_instruction'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        SizedBox(height: tokens.spaceLg),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxFacePreviewWidth),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(tokens.radiusLg),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (initializingCamera)
                      const ColoredBox(
                        color: AppColors.ink,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.white,
                          ),
                        ),
                      )
                    else if (cameraInitialized)
                      camera.buildPreview()
                    else
                      ColoredBox(
                        color: AppColors.ink,
                        child: Padding(
                          padding: EdgeInsets.all(tokens.spaceLg),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.no_photography_outlined,
                                color: AppColors.white,
                                size: 40,
                              ),
                              SizedBox(height: tokens.spaceMd),
                              Text(
                                cameraError ??
                                    FaceScanMessages.byCode['CAMERA_ERROR']!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.white),
                              ),
                              SizedBox(height: tokens.spaceMd),
                              Wrap(
                                spacing: tokens.spaceSm,
                                runSpacing: tokens.spaceSm,
                                children: [
                                  OutlinedButton(
                                    onPressed: onRetryCamera,
                                    child: const Text('Retry'),
                                  ),
                                  if (camera.status ==
                                      CameraInitStatus.permissionDenied)
                                    FilledButton(
                                      onPressed: () {
                                        unawaited(onOpenSettings());
                                      },
                                      child: const Text('Open settings'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    const IgnorePointer(
                      child: CustomPaint(painter: _FaceGuideOverlayPainter()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isUploading) ...[
          SizedBox(height: tokens.spaceMd),
          const SfgStatusBanner(
            tone: SfgStatusTone.warning,
            message: 'Checking face and liveness...',
            messageKey: Key('face_scan_checking_status'),
            showProgress: true,
          ),
        ],
        if (state.feedbackMessage != null) ...[
          SizedBox(height: tokens.spaceMd),
          _GuidanceBanner(message: state.feedbackMessage!, tokens: tokens),
        ],
        SizedBox(height: tokens.spaceLg),
        if (isReadyToComplete)
          FilledButton.icon(
            key: const Key('face_scan_complete_button'),
            onPressed: onComplete,
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Finish face enrolment'),
          )
        else
          FilledButton.icon(
            key: const Key('face_scan_capture_button'),
            onPressed: isUploading || !cameraInitialized ? null : onCapture,
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text('Capture ${pose.shortLabel.toLowerCase()}'),
          ),
      ],
    );
  }
}

class _PoseStatusChip extends StatelessWidget {
  const _PoseStatusChip({
    required this.pose,
    required this.accepted,
    required this.active,
  });

  final FacePose pose;
  final bool accepted;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bg = accepted
        ? tokens.successContainer
        : active
        ? tokens.warningContainer
        : tokens.disabledContainer;
    final fg = accepted
        ? tokens.success
        : active
        ? tokens.warning
        : tokens.disabled;

    return Chip(
      backgroundColor: bg,
      side: BorderSide(color: fg.withValues(alpha: active ? 0.6 : 0.2)),
      avatar: Icon(
        accepted
            ? Icons.check_circle
            : active
            ? Icons.radio_button_checked
            : Icons.circle_outlined,
        size: 16,
        color: fg,
      ),
      label: Text(
        pose.shortLabel,
        style: TextStyle(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _GuidanceBanner extends StatelessWidget {
  const _GuidanceBanner({required this.message, required this.tokens});

  final String message;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return SfgStatusBanner(
      key: const Key('face_scan_feedback_banner'),
      tone: SfgStatusTone.error,
      message: message,
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.tokens,
    required this.message,
    required this.requiresSignIn,
    required this.onRetry,
  });

  final AppTokens tokens;
  final String message;
  final bool requiresSignIn;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(tokens.spaceLg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: tokens.error, size: 48),
          SizedBox(height: tokens.spaceMd),
          Text(
            message,
            key: const Key('face_scan_error_message'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SizedBox(height: tokens.spaceLg),
          FilledButton(
            key: const Key('face_scan_retry_button'),
            onPressed: onRetry,
            child: Text(requiresSignIn ? 'Sign in again' : 'Start again'),
          ),
        ],
      ),
    );
  }
}

class _CenteredStatus extends StatelessWidget {
  const _CenteredStatus({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Static upright oval guide with a dark outer outline and white inner outline.
///
/// No moving animations or status overlays are drawn over the face.
class _FaceGuideOverlayPainter extends CustomPainter {
  const _FaceGuideOverlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.48),
      width: size.width * 0.64,
      height: size.height * 0.66,
    );
    final scrimPath = Path()
      ..addRect(Offset.zero & size)
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(scrimPath, Paint()..color = const Color(0x66171717));
    canvas.drawOval(
      ovalRect,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );
    canvas.drawOval(
      ovalRect,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
