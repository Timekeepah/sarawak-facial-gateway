import 'package:equatable/equatable.dart';

/// Account lifecycle states defined in `CONTRACT.md` section 4.
enum AccountState {
  pendingFace('pending_face'),
  pendingPin('pending_pin'),
  pendingReview('pending_review'),
  active('active'),
  suspended('suspended');

  const AccountState(this.value);
  final String value;

  static AccountState fromRaw(String? raw) {
    for (final state in values) {
      if (state.value == raw) {
        return state;
      }
    }
    return AccountState.pendingFace;
  }
}

/// Authenticated citizen session summary.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.displayName,
    required this.icNumberMasked,
    this.email = '',
    this.icNumber = '',
    this.accountState = AccountState.active,
    this.enrolmentStatus = 'ENROLMENT_COMPLETED',
  });

  final String id;
  final String displayName;
  final String icNumberMasked;
  final String email;
  final String icNumber;
  final AccountState accountState;
  final String enrolmentStatus;

  AuthUser copyWith({
    String? displayName,
    String? email,
    AccountState? accountState,
    String? enrolmentStatus,
  }) {
    return AuthUser(
      id: id,
      displayName: displayName ?? this.displayName,
      icNumberMasked: icNumberMasked,
      email: email ?? this.email,
      icNumber: icNumber,
      accountState: accountState ?? this.accountState,
      enrolmentStatus: enrolmentStatus ?? this.enrolmentStatus,
    );
  }

  @override
  List<Object?> get props => [
    id,
    displayName,
    icNumberMasked,
    email,
    icNumber,
    accountState,
    enrolmentStatus,
  ];
}

/// Data-source contract for sign-in, registration, resume, PIN, and activation.
abstract interface class AuthRepository {
  static const String invalidCredentialsMessage =
      'IC number or password is incorrect.';
  static const String suspendedMessage =
      'Your account is suspended. Contact the SFG administrator.';

  /// Broadcasts session changes whenever a user signs in, updates state, or signs out.
  Stream<AuthUser?> watchSession();

  /// Returns the current signed-in user in memory, or `null`.
  Future<AuthUser?> currentUser();

  /// Restores any persisted session across app restarts.
  Future<AuthUser?> restoreSession();

  /// Returns the current JWT bearer token for face service requests.
  Future<String?> getAccessToken();

  /// Signs in with a 12-digit IC number and password.
  Future<AuthUser> signIn({
    required String identifier,
    required String password,
  });

  /// Registers a new citizen account and signs them in at `pending_face`.
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String identifier,
    required String password,
    required String passwordConfirm,
  });

  /// Marks face enrolment complete in session state (after DB RPC succeeds).
  Future<AuthUser> markFaceEnrolmentCompleted();

  /// Saves the 6-digit payment PIN via `sfg_set_registration_pin`.
  Future<AuthUser> setRegistrationPin({
    required String pin,
    required String pinConfirm,
  });

  /// Activates the profile via `sfg_activate_profile`.
  Future<AuthUser> activateProfile();

  /// Reloads the current user's profile state from the backing store.
  Future<AuthUser?> refreshUser();

  /// Clears the active session.
  Future<void> signOut();

  /// Releases any internal stream controllers or subscriptions.
  void dispose();
}
