import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_event.dart';
import 'package:sfg_mobile/features/face_scan/bloc/face_scan_state.dart';
import 'package:sfg_mobile/features/face_scan/data/face_enrolment_repository.dart';
import 'package:sfg_mobile/features/face_scan/data/face_image_processor.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_messages.dart';
import 'package:sfg_mobile/features/face_scan/data/face_scan_models.dart';

class FaceScanBloc extends Bloc<FaceScanEvent, FaceScanState> {
  FaceScanBloc({
    required this._repository,
    this._imageProcessor = const FaceImageProcessor(),
    BiometricPurpose purpose = BiometricPurpose.enrol,
  }) : super(FaceScanState(purpose: purpose)) {
    on<FaceScanConsentToggled>(_onConsentToggled);
    on<FaceScanStarted>(_onStarted);
    on<FaceScanFrameCaptured>(_onFrameCaptured);
    on<FaceScanCompleted>(_onCompleted);
    on<FaceScanCancelled>(_onCancelled);
    on<FaceScanRestartRequested>(_onRestartRequested);
  }

  final FaceEnrolmentRepository _repository;
  final FaceImageProcessor _imageProcessor;

  void _onConsentToggled(
    FaceScanConsentToggled event,
    Emitter<FaceScanState> emit,
  ) {
    emit(state.copyWith(consentAccepted: event.accepted, clearFeedback: true));
  }

  Future<void> _onStarted(
    FaceScanStarted event,
    Emitter<FaceScanState> emit,
  ) async {
    if (!state.consentAccepted) {
      emit(
        state.copyWith(
          feedbackMessage: 'Please accept the consent text before starting.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        stage: FaceScanStage.starting,
        purpose: event.purpose,
        acceptedPoses: const [],
        clearFeedback: true,
        requiresNewSession: false,
        requiresSignIn: false,
      ),
    );

    try {
      final session = await _repository.startSession(event.purpose);
      emit(
        state.copyWith(
          stage: FaceScanStage.capturing,
          session: session,
          acceptedPoses: session.positionsComplete,
          clearFeedback: true,
        ),
      );
    } on FaceScanException catch (error) {
      emit(
        state.copyWith(
          stage: FaceScanStage.error,
          feedbackMessage: error.message,
          requiresNewSession: error.feedback.requiresNewSession,
          requiresSignIn: error.feedback.requiresSignIn,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          stage: FaceScanStage.error,
          feedbackMessage: FaceScanMessages.networkUnreachableMessage,
        ),
      );
    }
  }

  Future<void> _onFrameCaptured(
    FaceScanFrameCaptured event,
    Emitter<FaceScanState> emit,
  ) async {
    final session = state.session;
    if (session == null) {
      emit(
        state.copyWith(
          stage: FaceScanStage.error,
          feedbackMessage: FaceScanMessages.sessionEndedMessage,
          requiresNewSession: true,
        ),
      );
      return;
    }

    final pose = state.currentPose;
    emit(
      state.copyWith(
        stage: FaceScanStage.uploading,
        clearFeedback: true,
        requiresNewSession: false,
        requiresSignIn: false,
      ),
    );

    try {
      final jpegBytes = _imageProcessor.processToUprightJpeg(
        event.rawImageBytes,
      );
      final result = await _repository.submitCapture(
        session: session,
        pose: pose,
        jpegBytes: jpegBytes,
      );

      if (!result.isAccepted) {
        final feedback = FaceScanMessages.fromCaptureResult(result);
        // Stay on the exact same pose; never count a refused frame or auto-retry.
        emit(
          state.copyWith(
            stage: FaceScanStage.capturing,
            acceptedPoses: state.acceptedPoses,
            feedbackMessage: feedback.message,
          ),
        );
        return;
      }

      final updatedPoses = <String>{
        ...state.acceptedPoses,
        ...result.positionsComplete,
        pose.id,
      }.toList(growable: false);
      final allDone = FacePose.requiredOrder.every(
        (requiredPose) => updatedPoses.contains(requiredPose.id),
      );

      emit(
        state.copyWith(
          stage: allDone
              ? FaceScanStage.readyToComplete
              : FaceScanStage.capturing,
          acceptedPoses: updatedPoses,
          clearFeedback: true,
        ),
      );
    } on FormatException {
      emit(
        state.copyWith(
          stage: FaceScanStage.capturing,
          feedbackMessage: FaceScanMessages.invalidPictureMessage,
        ),
      );
    } on StateError {
      emit(
        state.copyWith(
          stage: FaceScanStage.capturing,
          feedbackMessage: FaceScanMessages.invalidPictureMessage,
        ),
      );
    } on FaceScanException catch (error) {
      emit(
        state.copyWith(
          stage:
              error.feedback.requiresNewSession || error.feedback.requiresSignIn
              ? FaceScanStage.error
              : FaceScanStage.capturing,
          feedbackMessage: error.message,
          requiresNewSession: error.feedback.requiresNewSession,
          requiresSignIn: error.feedback.requiresSignIn,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          stage: FaceScanStage.capturing,
          feedbackMessage: FaceScanMessages.networkUnreachableMessage,
        ),
      );
    }
  }

  Future<void> _onCompleted(
    FaceScanCompleted event,
    Emitter<FaceScanState> emit,
  ) async {
    final session = state.session;
    if (session == null) {
      emit(
        state.copyWith(
          stage: FaceScanStage.error,
          feedbackMessage: FaceScanMessages.sessionEndedMessage,
          requiresNewSession: true,
        ),
      );
      return;
    }
    if (!state.allPosesCaptured) {
      emit(
        state.copyWith(
          stage: FaceScanStage.capturing,
          feedbackMessage: FaceScanMessages.incompleteTemplatesMessage,
        ),
      );
      return;
    }

    emit(state.copyWith(stage: FaceScanStage.completing, clearFeedback: true));
    try {
      final result = await _repository.completeSession(session);
      emit(
        state.copyWith(
          stage: FaceScanStage.completed,
          clearSession: true,
          nextStep: result.nextStep,
          clearFeedback: true,
        ),
      );
    } on FaceScanException catch (error) {
      emit(
        state.copyWith(
          stage:
              error.feedback.requiresNewSession || error.feedback.requiresSignIn
              ? FaceScanStage.error
              : FaceScanStage.readyToComplete,
          feedbackMessage: error.message,
          requiresNewSession: error.feedback.requiresNewSession,
          requiresSignIn: error.feedback.requiresSignIn,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          stage: FaceScanStage.readyToComplete,
          feedbackMessage: FaceScanMessages.networkUnreachableMessage,
        ),
      );
    }
  }

  Future<void> _onCancelled(
    FaceScanCancelled event,
    Emitter<FaceScanState> emit,
  ) async {
    final session = state.session;
    if (session != null) {
      await _repository.cancelSession(session);
    }
    emit(
      FaceScanState(
        stage: FaceScanStage.consent,
        purpose: state.purpose,
        consentAccepted: state.consentAccepted,
      ),
    );
  }

  Future<void> _onRestartRequested(
    FaceScanRestartRequested event,
    Emitter<FaceScanState> emit,
  ) async {
    final session = state.session;
    if (session != null) {
      await _repository.cancelSession(session);
    }
    add(FaceScanStarted(purpose: state.purpose));
  }
}
