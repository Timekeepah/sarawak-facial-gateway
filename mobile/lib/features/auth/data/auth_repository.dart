import 'package:equatable/equatable.dart';

/// Authenticated citizen session summary.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.displayName,
    required this.icNumberMasked,
  });

  final String id;
  final String displayName;
  final String icNumberMasked;

  @override
  List<Object?> get props => [id, displayName, icNumberMasked];
}

/// Data-source contract for sign-in, registration, and session updates.
abstract interface class AuthRepository {
  /// Broadcasts session changes whenever a user signs in or out.
  Stream<AuthUser?> watchSession();

  /// Returns the current signed-in user, or `null` when signed out.
  Future<AuthUser?> currentUser();

  /// Signs in with a login identifier (such as IC number) and password.
  Future<AuthUser> signIn({
    required String identifier,
    required String password,
  });

  /// Registers a new citizen account.
  Future<AuthUser> register({
    required String fullName,
    required String identifier,
    required String password,
  });

  /// Clears the active session.
  Future<void> signOut();

  /// Releases any internal stream controllers or subscriptions.
  void dispose();
}
