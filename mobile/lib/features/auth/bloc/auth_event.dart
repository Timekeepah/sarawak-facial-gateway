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
    required this.identifier,
    required this.password,
  });

  final String fullName;
  final String identifier;
  final String password;

  @override
  List<Object?> get props => [fullName, identifier, password];
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

final class AuthSessionChanged extends AuthEvent {
  const AuthSessionChanged(this.user);

  final AuthUser? user;

  @override
  List<Object?> get props => [user];
}
