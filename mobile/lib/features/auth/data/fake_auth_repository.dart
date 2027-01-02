import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';

class _FakeCredential {
  _FakeCredential({required this.password, required this.user});
  final String password;
  AuthUser user;
}

/// In-memory fake implementation of [AuthRepository] supporting session restore,
/// wrong-password rejection, half-finished account resume states, and suspension.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    AuthUser? initialUser,
    Map<String, ({String password, AuthUser user})>? seededAccounts,
  }) : _currentUser = initialUser,
       _persistedSession = initialUser {
    if (seededAccounts != null) {
      for (final entry in seededAccounts.entries) {
        final normalized = entry.key.replaceAll(RegExp(r'\D'), '');
        _accounts[normalized] = _FakeCredential(
          password: entry.value.password,
          user: entry.value.user,
        );
      }
    }
  }

  final StreamController<AuthUser?> _sessionController =
      StreamController<AuthUser?>.broadcast();
  final Map<String, _FakeCredential> _accounts = {};

  AuthUser? _currentUser;
  AuthUser? _persistedSession;
  int _nextId = 1;

  AuthUser? get currentUserSync => _currentUser;

  /// Simulates closing and reopening the app: returns the persisted user.
  void simulateRestart() {
    _currentUser = null;
  }

  /// Simulates a backend account-state change (e.g. admin suspension) without
  /// pushing on the stream immediately, so the next refresh/resume detects it.
  void setAccountStateForTesting(String userId, AccountState nextState) {
    for (final entry in _accounts.values) {
      if (entry.user.id == userId) {
        entry.user = entry.user.copyWith(accountState: nextState);
      }
    }
    if (_currentUser?.id == userId &&
        !_accounts.containsKey(_currentUser!.icNumber)) {
      _accounts[_currentUser!.icNumber] = _FakeCredential(
        password: '',
        user: _currentUser!.copyWith(accountState: nextState),
      );
    }
    if (_persistedSession?.id == userId) {
      _persistedSession = _persistedSession!.copyWith(accountState: nextState);
    }
  }

  @override
  Stream<AuthUser?> watchSession() => _sessionController.stream;

  @override
  Future<AuthUser?> currentUser() async => _currentUser;

  @override
  Future<AuthUser?> restoreSession() async {
    if (_persistedSession == null) {
      _currentUser = null;
      return null;
    }
    final latest = _accounts[_persistedSession!.icNumber]?.user;
    _currentUser = latest ?? _persistedSession;
    _sessionController.add(_currentUser);
    return _currentUser;
  }

  @override
  Future<String?> getAccessToken() async {
    final user = _currentUser;
    if (user == null) {
      return null;
    }
    return 'fake-jwt-${user.id}';
  }

  @override
  Future<AuthUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final trimmedId = identifier.trim();
    if (trimmedId.isEmpty) {
      throw const AppFailure(
        'Enter your IC number to continue.',
        code: 'empty_identifier',
      );
    }
    if (password.trim().isEmpty) {
      throw const AppFailure(
        'Enter your password to continue.',
        code: 'empty_password',
      );
    }

    final normalized = trimmedId.replaceAll(RegExp(r'\D'), '');
    final existing = _accounts[normalized];
    if (existing != null) {
      if (existing.password != password) {
        throw const AppFailure(
          AuthRepository.invalidCredentialsMessage,
          code: 'invalid_credentials',
        );
      }
      _setSession(existing.user);
      return existing.user;
    }

    // If unknown account was entered during demo with wrong password marker, reject cleanly.
    if (password == 'wrong-password') {
      throw const AppFailure(
        AuthRepository.invalidCredentialsMessage,
        code: 'invalid_credentials',
      );
    }

    final user = AuthUser(
      id: 'demo-citizen-001',
      displayName: 'Demo Citizen',
      icNumber: normalized,
      icNumberMasked: AuthValidators.maskIc(trimmedId),
      email: 'demo@example.invalid',
      accountState: AccountState.active,
      enrolmentStatus: 'ENROLMENT_COMPLETED',
    );
    _accounts[normalized] = _FakeCredential(password: password, user: user);
    _setSession(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String identifier,
    required String password,
    required String passwordConfirm,
  }) async {
    AuthValidators.validateFullName(fullName);
    AuthValidators.validateEmail(email);
    final digits = AuthValidators.normalizeIc(identifier);
    AuthValidators.validatePassword(password, passwordConfirm);

    if (_accounts.containsKey(digits)) {
      throw const AppFailure(
        'That IC number is already registered.',
        code: 'ic_already_registered',
      );
    }

    final user = AuthUser(
      id: 'demo-citizen-${_nextId++}',
      displayName: fullName.trim(),
      email: email.trim(),
      icNumber: digits,
      icNumberMasked: AuthValidators.maskIc(digits),
      accountState: AccountState.pendingFace,
      enrolmentStatus: 'ENROLMENT_PENDING',
    );
    _accounts[digits] = _FakeCredential(password: password, user: user);
    _setSession(user);
    return user;
  }

  @override
  Future<AuthUser> markFaceEnrolmentCompleted() async {
    final user = _requireUser();
    final updated = user.accountState == AccountState.pendingFace
        ? user.copyWith(
            accountState: AccountState.pendingPin,
            enrolmentStatus: 'ENROLMENT_COMPLETED',
          )
        : user.copyWith(enrolmentStatus: 'ENROLMENT_COMPLETED');
    _updateStoredUser(updated);
    return updated;
  }

  @override
  Future<AuthUser> setRegistrationPin({
    required String pin,
    required String pinConfirm,
  }) async {
    final user = _requireUser();
    AuthValidators.validatePin(
      pin: pin,
      pinConfirm: pinConfirm,
      ic: user.icNumber,
    );
    final updated = user.copyWith(accountState: AccountState.pendingReview);
    _updateStoredUser(updated);
    return updated;
  }

  @override
  Future<AuthUser> activateProfile() async {
    final user = _requireUser();
    final updated = user.copyWith(
      accountState: AccountState.active,
      enrolmentStatus: 'ENROLMENT_COMPLETED',
    );
    _updateStoredUser(updated);
    return updated;
  }

  @override
  Future<AuthUser?> refreshUser() async {
    final user = _currentUser;
    if (user == null) {
      return null;
    }
    final latest = _accounts[user.icNumber]?.user ?? user;
    _setSession(latest);
    return latest;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _persistedSession = null;
    _sessionController.add(null);
  }

  @override
  void dispose() {
    unawaited(_sessionController.close());
  }

  AuthUser _requireUser() {
    final user = _currentUser;
    if (user == null) {
      throw const AppFailure(
        'Your session has expired. Sign in again.',
        code: 'session_expired',
      );
    }
    return user;
  }

  void _updateStoredUser(AuthUser updated) {
    if (_accounts.containsKey(updated.icNumber)) {
      _accounts[updated.icNumber]!.user = updated;
    }
    _setSession(updated);
  }

  void _setSession(AuthUser user) {
    _currentUser = user;
    _persistedSession = user;
    _sessionController.add(user);
  }
}
