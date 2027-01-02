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
    on<AuthErrorCleared>(_onErrorCleared);
    on<AuthSessionChanged>(_onSessionChanged);

    _sessionSubscription = _authRepository.watchSession().listen(
      (user) => add(AuthSessionChanged(user)),
    );
  }

  final AuthRepository _authRepository;
  late final StreamSubscription<AuthUser?> _sessionSubscription;
  int _sessionEpoch = 0;

  Future<void> _onSessionRequested(
    AuthSessionRequested event,
    Emitter<AuthState> emit,
  ) async {
    final epoch = _sessionEpoch;
    final user = await _authRepository.restoreSession();
    if (epoch != _sessionEpoch) {
      return;
    }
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
    final epoch = ++_sessionEpoch;
    emit(const AuthState.loading());
    try {
      final user = await _authRepository.signIn(
        identifier: event.identifier,
        password: event.password,
      );
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.unauthenticated(errorMessage: failure.message));
    } catch (_) {
      if (epoch != _sessionEpoch) {
        return;
      }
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
    final epoch = ++_sessionEpoch;
    emit(const AuthState.loading());
    try {
      final user = await _authRepository.register(
        fullName: event.fullName,
        email: event.email,
        identifier: event.identifier,
        password: event.password,
        passwordConfirm: event.passwordConfirm,
      );
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.unauthenticated(errorMessage: failure.message));
    } catch (_) {
      if (epoch != _sessionEpoch) {
        return;
      }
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
    final epoch = _sessionEpoch;
    try {
      final user = await _authRepository.markFaceEnrolmentCompleted();
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      if (epoch != _sessionEpoch) {
        return;
      }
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
    final epoch = _sessionEpoch;
    final existing = state.user;
    try {
      final user = await _authRepository.setRegistrationPin(
        pin: event.pin,
        pinConfirm: event.pinConfirm,
      );
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      if (epoch != _sessionEpoch) {
        return;
      }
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
    final epoch = _sessionEpoch;
    final existing = state.user;
    try {
      final user = await _authRepository.activateProfile();
      if (epoch != _sessionEpoch) {
        return;
      }
      emit(AuthState.authenticated(user));
    } on AppFailure catch (failure) {
      if (epoch != _sessionEpoch) {
        return;
      }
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
    _sessionEpoch++;
    emit(const AuthState.unauthenticated());
    try {
      await _authRepository.signOut();
    } catch (_) {
      // Local session is already ended; ignore remote sign-out failures.
    }
  }

  Future<void> _onProfileRefreshRequested(
    AuthProfileRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (!state.isAuthenticated) {
      return;
    }
    final epoch = _sessionEpoch;
    try {
      final user = await _authRepository.refreshUser();
      if (epoch != _sessionEpoch || !state.isAuthenticated) {
        return;
      }
      if (user == null) {
        emit(const AuthState.unauthenticated());
      } else if (user != state.user) {
        emit(AuthState.authenticated(user));
      }
    } catch (_) {
      // Transient offline errors keep the current session state.
    }
  }

  void _onErrorCleared(AuthErrorCleared event, Emitter<AuthState> emit) {
    if (state.errorMessage == null) {
      return;
    }
    emit(AuthState(status: state.status, user: state.user));
  }

  void _onSessionChanged(AuthSessionChanged event, Emitter<AuthState> emit) {
    final user = event.user;
    if (user == null) {
      _sessionEpoch++;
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
