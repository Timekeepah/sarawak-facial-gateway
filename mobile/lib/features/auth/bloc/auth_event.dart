import 'package:equatable/equatable.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

final class AuthSessionRequested extends AuthEvent {
  const AuthSessionRequested();
}

final class AuthSignInRequested extends AuthEvent {
  const AuthSignInRequested({required this.identifier, required this.password});

  final String identifier;
  final String password;

  @override
  List<Object?> get props => [identifier, password];
}

final class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.fullName,
    required this.email,
    required this.identifier,
    required this.password,
    required this.passwordConfirm,
  });

  final String fullName;
  final String email;
  final String identifier;
  final String password;
  final String passwordConfirm;

  @override
  List<Object?> get props => [
    fullName,
    email,
    identifier,
    password,
    passwordConfirm,
  ];
}

final class AuthFaceEnrolmentCompleted extends AuthEvent {
  const AuthFaceEnrolmentCompleted();
}

final class AuthPinSubmitted extends AuthEvent {
  const AuthPinSubmitted({required this.pin, required this.pinConfirm});

  final String pin;
  final String pinConfirm;

  @override
  List<Object?> get props => [pin, pinConfirm];
}

final class AuthActivateRequested extends AuthEvent {
  const AuthActivateRequested();
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

final class AuthProfileRefreshRequested extends AuthEvent {
  const AuthProfileRefreshRequested();
}

final class AuthErrorCleared extends AuthEvent {
  const AuthErrorCleared();
}

final class AuthSessionChanged extends AuthEvent {
  const AuthSessionChanged(this.user);

  final AuthUser? user;

  @override
  List<Object?> get props => [user];
}
