import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required this._authRepository}) : super(const AuthState.unknown()) {
    on<AuthSessionRequested>(_onSessionRequested);
    on<AuthSignInRequested>(_onSignInRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthFaceEnrolmentCompleted>(_onFaceEnrolmentCompleted);
    on<AuthPinSubmitted>(_onPinSubmitted);
    on<AuthActivateRequested>(_onActivateRequested);
    on<AuthSignOutRequested>(_onSignOutRequested);
    on<AuthProfileRefreshRequested>(_onProfileRefreshRequested);
    on<AuthSessionChanged>(_onSessionChanged);

    _sessionSubscription = _authRepository.watchSession().listen(
      (user) => add(AuthSessionChanged(user)),
    );
  }

  final AuthRepository _authRepository;
  late final StreamSubscription<AuthUser?> _sessionSubscription;

  Future<void> _onSessionRequested(
    AuthSessionRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = await _authRepository.restoreSession();
    if (user == null) {
      emit(const AuthState.unauthenticated());
    } else {
      emit(AuthState.authenticated(user));
    }
  }

  Future<void> _onSignInRequested(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      final user = await _authRepository.signIn(
        identifier: event.identifier,
        password: event.password,
      );
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      emit(AuthState.unauthenticated(errorMessage: failure.message));
    } catch (_) {
      emit(
        const AuthState.unauthenticated(
          errorMessage: 'Unable to sign in right now. Please try again.',
        ),
      );
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      final user = await _authRepository.register(
        fullName: event.fullName,
        email: event.email,
        identifier: event.identifier,
        password: event.password,
        passwordConfirm: event.passwordConfirm,
      );
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      emit(AuthState.unauthenticated(errorMessage: failure.message));
    } catch (_) {
      emit(
        const AuthState.unauthenticated(
          errorMessage: 'Unable to create account right now. Please try again.',
        ),
      );
    }
  }

  Future<void> _onFaceEnrolmentCompleted(
    AuthFaceEnrolmentCompleted event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final user = await _authRepository.markFaceEnrolmentCompleted();
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      final existing = state.user;
      emit(
        existing == null
            ? AuthState.unauthenticated(errorMessage: failure.message)
            : AuthState(
                status: AuthStatus.authenticated,
                user: existing,
                errorMessage: failure.message,
              ),
      );
    }
  }

  Future<void> _onPinSubmitted(
    AuthPinSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final existing = state.user;
    try {
      final user = await _authRepository.setRegistrationPin(
        pin: event.pin,
        pinConfirm: event.pinConfirm,
      );
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      emit(
        existing == null
            ? AuthState.unauthenticated(errorMessage: failure.message)
            : AuthState(
                status: AuthStatus.authenticated,
                user: existing,
                errorMessage: failure.message,
              ),
      );
    }
  }

  Future<void> _onActivateRequested(
    AuthActivateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final existing = state.user;
    try {
      final user = await _authRepository.activateProfile();
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      emit(
        existing == null
            ? AuthState.unauthenticated(errorMessage: failure.message)
            : AuthState(
                status: AuthStatus.authenticated,
                user: existing,
                errorMessage: failure.message,
              ),
      );
    }
  }

  Future<void> _onSignOutRequested(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.signOut();
    emit(const AuthState.unauthenticated());
  }

  Future<void> _onProfileRefreshRequested(
    AuthProfileRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (!state.isAuthenticated) {
      return;
    }
    try {
      final user = await _authRepository.refreshUser();
      if (user == null) {
        emit(const AuthState.unauthenticated());
      } else if (user != state.user) {
        emit(AuthState.authenticated(user));
      }
    } catch (_) {
      // Transient offline errors keep the current session state.
    }
  }

  void _onSessionChanged(AuthSessionChanged event, Emitter<AuthState> emit) {
    final user = event.user;
    if (user == null) {
      emit(const AuthState.unauthenticated());
    } else {
      emit(AuthState.authenticated(user));
    }
  }

  @override
  Future<void> close() async {
    await _sessionSubscription.cancel();
    await super.close();
  }
}
