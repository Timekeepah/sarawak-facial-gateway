import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/core/models/session_epoch.dart';
import 'package:sfg_mobile/core/storage/sfg_local_db.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

/// Live Supabase implementation of [AuthRepository] matching `CONTRACT.md` section 5.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required this._client,
    this._localDb,
    this.onSignOutCleanup,
    SessionEpoch? sessionEpoch,
    this.signOutTimeout = const Duration(seconds: 5),
  }) : _epoch = sessionEpoch ?? SessionEpoch() {
    try {
      _lastKnownUserId =
          _client.auth.currentUser?.id ?? _client.auth.currentSession?.user.id;
    } catch (_) {
      // Mocked clients may not stub currentUser/currentSession.
    }
    try {
      _authStateSubscription = _client.auth.onAuthStateChange.listen(
        (data) {
          final session = data.session;
          if (session != null) {
            _lastKnownUserId = session.user.id;
            return;
          }
          if (data.event == AuthChangeEvent.signedOut || session == null) {
            final userId = _cachedUser?.id ?? _lastKnownUserId;
            if (_cachedUser != null ||
                userId != null ||
                _cleanedEpoch != _epoch.current) {
              final epoch = _epoch.advance();
              _cachedUser = null;
              _lastKnownUserId = null;
              if (!_sessionController.isClosed) {
                _sessionController.add(null);
              }
              unawaited(_runLocalCleanupOnce(userId, epoch));
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          // Transient refresh errors (e.g. AuthRetryableFetchException when
          // offline) must not escape as uncaught errors or sign the user out.
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Mocked clients in tests may not stub onAuthStateChange.
    }
  }

  final SupabaseClient _client;
  final SfgLocalDb? _localDb;
  final Future<void> Function(String userId)? onSignOutCleanup;
  final SessionEpoch _epoch;
  final Duration signOutTimeout;
  final StreamController<AuthUser?> _sessionController =
      StreamController<AuthUser?>.broadcast();
  StreamSubscription<AuthState>? _authStateSubscription;
  AuthUser? _cachedUser;
  String? _lastKnownUserId;
  int _cleanedEpoch = -1;

  static const Set<String> _invalidSessionCodes = {
    '401',
    '403',
    'PGRST301',
    'PGRST302',
  };

  Future<void> _runLocalCleanupOnce(String? userId, int epoch) async {
    if (userId == null || userId.isEmpty || _cleanedEpoch == epoch) {
      return;
    }
    _cleanedEpoch = epoch;
    try {
      await _localDb?.deleteAllDataForUser(userId);
    } catch (_) {
      // Best-effort cleanup only.
    }
    try {
      await onSignOutCleanup?.call(userId);
    } catch (_) {
      // Best-effort cleanup only.
    }
  }

  @override
  Stream<AuthUser?> watchSession() => _sessionController.stream;

  @override
  Future<AuthUser?> currentUser() async => _cachedUser;

  @override
  Future<AuthUser?> restoreSession() async {
    final epoch = _epoch.current;
    final session = _client.auth.currentSession;
    if (session == null) {
      _cachedUser = null;
      return null;
    }
    _lastKnownUserId = session.user.id;
    var activeSession = session;
    if (activeSession.isExpired) {
      Session? refreshed;
      try {
        refreshed = await _client.auth.getSession().timeout(
          const Duration(seconds: 5),
        );
      } catch (error) {
        if (epoch != _epoch.current) {
          return null;
        }
        if (_isSessionInvalidError(error)) {
          try {
            await signOut();
          } catch (_) {
            // Local session is already invalidated.
          }
        } else {
          // Offline / retryable error: lock account for now, keep saved session
          // and local receipts untouched so the next online launch can refresh.
          _cachedUser = null;
        }
        return null;
      }
      if (epoch != _epoch.current || refreshed == null || refreshed.isExpired) {
        _cachedUser = null;
        return null;
      }
      activeSession = refreshed;
      _lastKnownUserId = activeSession.user.id;
    }
    try {
      final user = await _fetchProfile(activeSession.user.id);
      if (epoch != _epoch.current ||
          _client.auth.currentUser?.id != activeSession.user.id) {
        return null;
      }
      await _saveCachedProfile(user);
      if (epoch != _epoch.current) {
        return null;
      }
      _cachedUser = user;
      _lastKnownUserId = user.id;
      _sessionController.add(user);
      return user;
    } catch (error) {
      if (epoch != _epoch.current) {
        return null;
      }
      if (_isSessionInvalidError(error)) {
        try {
          await signOut();
        } catch (_) {
          // Local session already ended.
        }
        return null;
      }
      if (activeSession.isExpired) {
        return null;
      }
      final cached = await _loadCachedProfile(activeSession.user.id);
      if (epoch != _epoch.current) {
        return null;
      }
      if (cached != null) {
        _cachedUser = cached;
        _lastKnownUserId = cached.id;
        _sessionController.add(cached);
        return cached;
      }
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
    final epoch = _epoch.advance();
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
      _lastKnownUserId = authUser.id;
      final user = await _fetchProfile(authUser.id);
      if (epoch != _epoch.current) {
        throw const AppFailure(
          'Session changed during sign-in. Please try again.',
          code: 'session_changed',
        );
      }
      await _saveCachedProfile(user);
      if (epoch != _epoch.current) {
        throw const AppFailure(
          'Session changed during sign-in. Please try again.',
          code: 'session_changed',
        );
      }
      _cachedUser = user;
      _lastKnownUserId = user.id;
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
    final epoch = _epoch.current;
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      final previousUserId = _cachedUser?.id ?? _lastKnownUserId;
      final newEpoch = _epoch.advance();
      _cachedUser = null;
      _lastKnownUserId = null;
      if (!_sessionController.isClosed) {
        _sessionController.add(null);
      }
      await _runLocalCleanupOnce(previousUserId, newEpoch);
      return null;
    }
    try {
      final user = await _fetchProfile(userId);
      if (epoch != _epoch.current || _client.auth.currentUser?.id != userId) {
        return null;
      }
      await _saveCachedProfile(user);
      if (epoch != _epoch.current) {
        return null;
      }
      _cachedUser = user;
      _lastKnownUserId = user.id;
      _sessionController.add(user);
      return user;
    } catch (error) {
      if (epoch != _epoch.current) {
        return null;
      }
      if (_isSessionInvalidError(error)) {
        try {
          await signOut();
        } catch (_) {
          // Local session is already ended.
        }
        return null;
      }
      if (_client.auth.currentUser?.id != userId) {
        _cachedUser = null;
        return null;
      }
      return _cachedUser;
    }
  }

  @override
  Future<void> signOut() async {
    final epoch = _epoch.advance();
    final previousUserId =
        _cachedUser?.id ?? _client.auth.currentUser?.id ?? _lastKnownUserId;
    _cachedUser = null;
    _lastKnownUserId = null;
    if (!_sessionController.isClosed) {
      _sessionController.add(null);
    }
    Object? remoteSignOutError;
    final remoteSignOut = Future<void>.sync(() => _client.auth.signOut())
        .catchError((Object error) {
          remoteSignOutError = error;
        });
    await _runLocalCleanupOnce(previousUserId, epoch);
    await remoteSignOut.timeout(signOutTimeout, onTimeout: () {});
    if (remoteSignOutError != null) {
      throw remoteSignOutError!;
    }
  }

  @override
  void dispose() {
    unawaited(_authStateSubscription?.cancel());
    unawaited(_sessionController.close());
  }

  bool _isSessionInvalidError(Object error) {
    if (error is AuthRetryableFetchException) {
      return false;
    }
    if (error is AuthException) {
      return true;
    }
    if (error is PostgrestException) {
      final code = (error.code ?? '').trim();
      if (_invalidSessionCodes.contains(code)) {
        return true;
      }
      final msg = '${error.message} ${error.details ?? ''}'.toLowerCase();
      return msg.contains('jwt') ||
          msg.contains('authentication_required') ||
          msg.contains('invalid token') ||
          msg.contains('unauthorized') ||
          msg.contains('session');
    }
    return false;
  }

  Future<void> _saveCachedProfile(AuthUser user) async {
    final db = _localDb;
    if (db == null) {
      return;
    }
    try {
      await db.upsertCachedProfile({
        'user_id': user.id,
        'display_name': user.displayName,
        'email': '',
        'ic_number': '',
        'ic_number_masked': user.icNumberMasked,
        'profile_state': user.accountState.value,
        'enrolment_status': user.enrolmentStatus,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // Best-effort cache write only.
    }
  }

  Future<AuthUser?> _loadCachedProfile(String userId) async {
    final db = _localDb;
    if (db == null) {
      return null;
    }
    try {
      final row = await db.getCachedProfile(userId);
      if (row == null) {
        return null;
      }
      return AuthUser(
        id: row['user_id'] as String? ?? userId,
        displayName: row['display_name'] as String? ?? 'Citizen',
        email: row['email'] as String? ?? '',
        icNumber: row['ic_number'] as String? ?? '',
        icNumberMasked: row['ic_number_masked'] as String? ?? '',
        accountState: AccountState.fromRaw(row['profile_state'] as String?),
        enrolmentStatus: row['enrolment_status'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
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
