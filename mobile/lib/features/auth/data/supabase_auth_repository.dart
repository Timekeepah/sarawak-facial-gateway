import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

/// Live Supabase implementation of [AuthRepository] matching `CONTRACT.md` section 5.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({required this._client});

  final SupabaseClient _client;
  final StreamController<AuthUser?> _sessionController =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _cachedUser;

  @override
  Stream<AuthUser?> watchSession() => _sessionController.stream;

  @override
  Future<AuthUser?> currentUser() async => _cachedUser;

  @override
  Future<AuthUser?> restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      _cachedUser = null;
      return null;
    }
    try {
      final user = await _fetchProfile(session.user.id);
      _cachedUser = user;
      _sessionController.add(user);
      return user;
    } catch (_) {
      await signOut();
      return null;
    }
  }

  @override
  Future<String?> getAccessToken() async =>
      _client.auth.currentSession?.accessToken;

  @override
  Future<AuthUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final email = AuthValidators.internalIdentityEmail(identifier);
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final authUser = response.user;
      if (authUser == null || response.session == null) {
        throw const AppFailure(
          AuthRepository.invalidCredentialsMessage,
          code: 'invalid_credentials',
        );
      }
      final user = await _fetchProfile(authUser.id);
      _cachedUser = user;
      _sessionController.add(user);
      return user;
    } on AuthException catch (error) {
      throw _mapAuthError(error);
    } on AppFailure {
      rethrow;
    } catch (_) {
      throw const AppFailure(
        'No connection. Please check your internet and try again.',
        code: 'network_error',
      );
    }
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

    try {
      final response = await _client.functions.invoke(
        'register-citizen',
        body: {
          'ic': digits,
          'full_name': fullName.trim(),
          'email': email.trim(),
          'password': password,
          'password_confirm': passwordConfirm,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        final data = response.data;
        final message = data is Map && data['message'] is String
            ? data['message'] as String
            : 'Unable to register right now.';
        throw AppFailure(message, code: 'register_failed');
      }
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map && details['message'] is String
          ? details['message'] as String
          : 'Unable to register right now.';
      throw AppFailure(message, code: 'register_failed');
    }

    return signIn(identifier: digits, password: password);
  }

  @override
  Future<AuthUser> markFaceEnrolmentCompleted() async {
    final user = await refreshUser();
    if (user == null) {
      throw const AppFailure(
        'Sign in again to continue.',
        code: 'session_expired',
      );
    }
    return user;
  }

  @override
  Future<AuthUser> setRegistrationPin({
    required String pin,
    required String pinConfirm,
  }) async {
    final current = _cachedUser;
    AuthValidators.validatePin(
      pin: pin,
      pinConfirm: pinConfirm,
      ic: current?.icNumber ?? '',
    );
    try {
      await _client.rpc<void>(
        'sfg_set_registration_pin',
        params: {'p_pin': pin},
      );
      final refreshed = await refreshUser();
      if (refreshed == null) {
        throw const AppFailure(
          'Sign in again to continue.',
          code: 'session_expired',
        );
      }
      return refreshed;
    } on PostgrestException catch (error) {
      final recovered = await _tryRecoverProfile({
        AccountState.pendingReview,
        AccountState.active,
      });
      if (recovered != null) {
        return recovered;
      }
      throw _mapRpcError(error, fallback: 'Unable to save the PIN.');
    } catch (_) {
      final recovered = await _tryRecoverProfile({
        AccountState.pendingReview,
        AccountState.active,
      });
      if (recovered != null) {
        return recovered;
      }
      throw const AppFailure(
        'Unable to confirm PIN setup. Please check your connection and try again.',
        code: 'network_error',
      );
    }
  }

  @override
  Future<AuthUser> activateProfile() async {
    try {
      await _client.rpc<void>('sfg_activate_profile');
      final refreshed = await refreshUser();
      if (refreshed == null) {
        throw const AppFailure(
          'Sign in again to continue.',
          code: 'session_expired',
        );
      }
      return refreshed;
    } on PostgrestException catch (error) {
      final recovered = await _tryRecoverProfile({AccountState.active});
      if (recovered != null) {
        return recovered;
      }
      throw _mapRpcError(error, fallback: 'Unable to activate your account.');
    } catch (_) {
      final recovered = await _tryRecoverProfile({AccountState.active});
      if (recovered != null) {
        return recovered;
      }
      throw const AppFailure(
        'Unable to confirm activation. Please check your connection and try again.',
        code: 'network_error',
      );
    }
  }

  Future<AuthUser?> _tryRecoverProfile(Set<AccountState> acceptedStates) async {
    try {
      final refreshed = await refreshUser();
      if (refreshed != null &&
          acceptedStates.contains(refreshed.accountState)) {
        return refreshed;
      }
    } catch (_) {
      // Best-effort re-read only.
    }
    return null;
  }

  @override
  Future<AuthUser?> refreshUser() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      _cachedUser = null;
      _sessionController.add(null);
      return null;
    }
    final user = await _fetchProfile(userId);
    _cachedUser = user;
    _sessionController.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    _cachedUser = null;
    _sessionController.add(null);
  }

  @override
  void dispose() {
    unawaited(_sessionController.close());
  }

  Future<AuthUser> _fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select('id,ic_number,full_name,email,enrolment_status,profile_state')
        .eq('id', userId)
        .single();

    final ic = row['ic_number'] as String? ?? '';
    return AuthUser(
      id: row['id'] as String,
      displayName: row['full_name'] as String? ?? 'Citizen',
      email: row['email'] as String? ?? '',
      icNumber: ic.replaceAll(RegExp(r'\D'), ''),
      icNumberMasked: AuthValidators.maskIc(ic),
      accountState: AccountState.fromRaw(row['profile_state'] as String?),
      enrolmentStatus: row['enrolment_status'] as String? ?? '',
    );
  }

  AppFailure _mapAuthError(AuthException error) {
    final msg = error.message.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return const AppFailure(
        AuthRepository.invalidCredentialsMessage,
        code: 'invalid_credentials',
      );
    }
    if (msg.contains('email not confirmed')) {
      return const AppFailure(
        'This account is not ready for login.',
        code: 'email_not_confirmed',
      );
    }
    return AppFailure(error.message, code: 'auth_error');
  }

  AppFailure _mapRpcError(
    PostgrestException error, {
    required String fallback,
  }) {
    final text = '${error.message} ${error.details ?? ''}'.toLowerCase();
    if (text.contains('invalid_pin')) {
      return const AppFailure(
        'Choose a valid six-digit PIN.',
        code: 'invalid_pin',
      );
    }
    if (text.contains('pin_not_ready')) {
      return const AppFailure(
        'Complete face enrolment before setting a PIN.',
        code: 'pin_not_ready',
      );
    }
    if (text.contains('profile_not_ready')) {
      return const AppFailure(
        'Finish all registration steps before activating.',
        code: 'profile_not_ready',
      );
    }
    return AppFailure(error.message.isNotEmpty ? error.message : fallback);
  }
}
