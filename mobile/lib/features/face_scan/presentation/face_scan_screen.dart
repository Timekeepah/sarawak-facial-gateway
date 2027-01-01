import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_stepper.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_state.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';
import 'package:sfg_mobile/features/face_scan/presentation/camera_capture_controller.dart';

/// Screens 5 (Consent), 6 (Face scan), and 17 (Face scan error).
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
    final isReenrol = widget.purpose == BiometricPurpose.reenrol;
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
        child: BlocConsumer<FaceScanBloc, FaceScanState>(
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
            final title = switch (state.stage) {
              FaceScanStage.consent => isReenrol ? 'Re-enrol face' : 'Consent',
              _ => isReenrol ? 'Re-enrol face' : 'Face scan',
            };

            return SfgDoorwayScaffold(
              headerHeight: 150,
              title: title,
              backKey: const Key('face_scan_back_button'),
              onBack: _handleCancel,
              body: switch (state.stage) {
                FaceScanStage.consent => _ConsentView(
                  showStepper: !isReenrol,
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
                  showStepper: !isReenrol,
                  state: state,
                  camera: _camera,
                  cameraInitialized: _cameraInitialized,
                  initializingCamera: _initializingCamera,
                  cameraError: _cameraError,
                  onCapture: _capturePose,
                  onOpenSettings: _camera.openSettings,
                  onComplete: () => _bloc.add(const FaceScanCompleted()),
                  onRetryCamera: _ensureCameraReady,
                  onCancel: _handleCancel,
                ),
              },
            );
          },
        ),
      ),
    );
  }
}

class _ConsentView extends StatelessWidget {
  const _ConsentView({
    required this.showStepper,
    required this.accepted,
    required this.feedbackMessage,
    required this.onToggle,
    required this.onStart,
  });

  final bool showStepper;
  final bool accepted;
  final String? feedbackMessage;
  final ValueChanged<bool> onToggle;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showStepper) ...[
          const SfgOnboardingStepper(currentStep: 2),
          const SizedBox(height: 20),
        ],
        const _ConsentRow(
          svgIcon: 'camera',
          text: 'Camera frames are sent to the SFG face service to identify you at participating kiosks.',
        ),
        const SizedBox(height: 12),
        const _ConsentRow(
          svgIcon: 'shield-check',
          text: 'We use an encrypted numeric face template, never a permanent camera picture.',
        ),
        const SizedBox(height: 12),
        const _ConsentRow(
          svgIcon: 'face-refresh',
          text: 'Re-enrolment replaces the active template; earlier versions may remain stored.',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.tintSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.peach),
          ),
          child: const Text(
            FaceScanMessages.consentText,
            key: Key('face_scan_consent_text'),
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.ink,
              fontSize: 13,
              height: 19 / 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          key: const Key('face_scan_consent_checkbox'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => onToggle(!accepted),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Checkbox(
                    value: accepted,
                    onChanged: (value) => onToggle(value ?? false),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'I agree to face enrolment for SFG.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      height: 22 / 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (feedbackMessage != null) ...[
          const SizedBox(height: 14),
          SfgStatusBanner(
            key: const Key('face_scan_feedback_banner'),
            tone: SfgStatusTone.error,
            message: feedbackMessage!,
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('face_scan_consent_continue'),
          onPressed: accepted ? onStart : null,
          child: const Text('Agree and continue'),
        ),
      ],
    );
  }
}

class _ConsentRow extends StatelessWidget {
  const _ConsentRow({required this.svgIcon, required this.text});

  final String svgIcon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.tint,
          ),
          alignment: Alignment.center,
          child: SfgIcon(svgIcon, size: 20, color: AppColors.lintel),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              height: 22 / 15,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _CaptureView extends StatelessWidget {
  const _CaptureView({
    required this.showStepper,
    required this.state,
    required this.camera,
    required this.cameraInitialized,
    required this.initializingCamera,
    required this.cameraError,
    required this.onCapture,
    required this.onOpenSettings,
    required this.onComplete,
    required this.onRetryCamera,
    required this.onCancel,
  });

  final bool showStepper;
  final FaceScanState state;
  final CameraCaptureController camera;
  final bool cameraInitialized;
  final bool initializingCamera;
  final String? cameraError;
  final VoidCallback onCapture;
  final Future<void> Function() onOpenSettings;
  final VoidCallback onComplete;
  final VoidCallback onRetryCamera;
  final VoidCallback onCancel;

  String _poseInstruction(FacePose pose) {
    return switch (pose) {
      FacePose.front => 'Look straight at the camera',
      FacePose.right => 'Turn your head slightly right',
      FacePose.left => 'Turn your head slightly left',
    };
  }

  String _poseArtName(FacePose pose) {
    return switch (pose) {
      FacePose.front => 'pose-front',
      FacePose.right => 'pose-right',
      FacePose.left => 'pose-left',
    };
  }

  @override
  Widget build(BuildContext context) {
    final pose = state.currentPose;
    final isUploading = state.stage == FaceScanStage.uploading;
    final isReadyToComplete = state.stage == FaceScanStage.readyToComplete;
    final hasError = state.feedbackMessage != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showStepper) ...[
          const SfgOnboardingStepper(currentStep: 3),
          const SizedBox(height: 16),
        ],
        // Camera frame: dark #171717, radius 22, camera-guide.svg overlay,
        // red 4 dp outline on error (screen 17).
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              height: 210,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(22),
                border: hasError
                    ? Border.all(color: AppColors.red, width: 4)
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (initializingCamera)
                    const Center(
                      child: CircularProgressIndicator(color: AppColors.paper),
                    )
                  else if (cameraInitialized)
                    camera.buildPreview()
                  else
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SfgIcon(
                            'camera',
                            size: 32,
                            color: AppColors.paper,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            cameraError ??
                                FaceScanMessages.byCode['CAMERA_ERROR']!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: AppColors.paper,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(96, 48),
                                  foregroundColor: AppColors.paper,
                                  side: const BorderSide(
                                    color: AppColors.paper,
                                  ),
                                ),
                                onPressed: onRetryCamera,
                                child: const Text('Retry'),
                              ),
                              if (camera.status ==
                                  CameraInitStatus.permissionDenied)
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(120, 48),
                                  ),
                                  onPressed: () {
                                    unawaited(onOpenSettings());
                                  },
                                  child: const Text('Settings'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  const ExcludeSemantics(
                    child: IgnorePointer(
                      child: Center(child: SfgArt('camera-guide', height: 186)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Three calm pose cards: Front, Right, Left.
        Row(
          children: [
            for (var i = 0; i < FacePose.requiredOrder.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _PoseCard(
                  pose: FacePose.requiredOrder[i],
                  artName: _poseArtName(FacePose.requiredOrder[i]),
                  accepted: state.acceptedPoses.contains(
                    FacePose.requiredOrder[i].id,
                  ),
                  active:
                      !isReadyToComplete && FacePose.requiredOrder[i] == pose,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Text(
          isReadyToComplete
              ? 'All 3 positions accepted'
              : _poseInstruction(pose),
          key: const Key('face_scan_pose_title'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 20,
            height: 26 / 20,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isReadyToComplete
              ? 'Finish below to seal and save your encrypted template.'
              : 'Hold still in good light.',
          key: const Key('face_scan_pose_instruction'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            height: 20 / 14,
            color: AppColors.slate,
          ),
        ),
        if (isUploading) ...[
          const SizedBox(height: 14),
          const SfgStatusBanner(
            tone: SfgStatusTone.warning,
            message: 'Checking face and liveness...',
            messageKey: Key('face_scan_checking_status'),
            showProgress: true,
          ),
        ],
        if (hasError) ...[
          const SizedBox(height: 14),
          SfgStatusBanner(
            key: const Key('face_scan_feedback_banner'),
            tone: SfgStatusTone.error,
            message: state.feedbackMessage!,
          ),
        ],
        const SizedBox(height: 20),
        if (isReadyToComplete)
          FilledButton(
            key: const Key('face_scan_complete_button'),
            onPressed: onComplete,
            child: const Text('Finish face enrolment'),
          )
        else
          FilledButton(
            key: const Key('face_scan_capture_button'),
            onPressed: isUploading || !cameraInitialized ? null : onCapture,
            child: Text(
              hasError
                  ? 'Capture again'
                  : 'Capture ${pose.shortLabel.toLowerCase()}',
            ),
          ),
        const SizedBox(height: 4),
        TextButton(onPressed: onCancel, child: const Text('Cancel scan')),
      ],
    );
  }
}

class _PoseCard extends StatelessWidget {
  const _PoseCard({
    required this.pose,
    required this.artName,
    required this.accepted,
    required this.active,
  });

  final FacePose pose;
  final String artName;
  final bool accepted;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final bg = accepted
        ? AppColors.greenSoft
        : active
        ? AppColors.tintSoft
        : AppColors.paper;
    final borderColor = accepted
        ? AppColors.green
        : active
        ? AppColors.door
        : AppColors.grey300;
    final borderWidth = active ? 3.0 : 1.5;
    final labelColor = accepted
        ? AppColors.green
        : active
        ? AppColors.lintel
        : AppColors.slate;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.topRight,
            children: [
              SfgArt(artName, height: 52),
              if (accepted)
                Container(
                  width: 18,
                  height: 18,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.green,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.check,
                    size: 12,
                    color: AppColors.paper,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            pose.shortLabel,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: labelColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.requiresSignIn,
    required this.onRetry,
  });

  final String message;
  final bool requiresSignIn;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: SfgIcon('alert', size: 48, color: AppColors.red)),
          const SizedBox(height: 16),
          Text(
            message,
            key: const Key('face_scan_error_message'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 24),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.door),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
