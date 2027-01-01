import 'dart:async';

import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';

/// In-memory fake implementation of [AuthRepository] using synthetic demo data.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initialUser}) : _currentUser = initialUser;

  final StreamController<AuthUser?> _sessionController =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  Stream<AuthUser?> watchSession() => _sessionController.stream;

  @override
  Future<AuthUser?> currentUser() async => _currentUser;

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

    final user = AuthUser(
      id: 'demo-citizen-001',
      displayName: 'Demo Citizen',
      icNumberMasked: _maskIdentifier(trimmedId),
    );
    _currentUser = user;
    _sessionController.add(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String identifier,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedId = identifier.trim();
    if (trimmedName.isEmpty) {
      throw const AppFailure(
        'Enter your full name to register.',
        code: 'empty_name',
      );
    }
    if (trimmedId.isEmpty) {
      throw const AppFailure(
        'Enter your IC number to register.',
        code: 'empty_identifier',
      );
    }
    if (password.length < 6) {
      throw const AppFailure(
        'Use at least 6 characters for your demo password.',
        code: 'weak_password',
      );
    }

    final user = AuthUser(
      id: 'demo-citizen-001',
      displayName: trimmedName,
      icNumberMasked: _maskIdentifier(trimmedId),
    );
    _currentUser = user;
    _sessionController.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _sessionController.add(null);
  }

  @override
  void dispose() {
    unawaited(_sessionController.close());
  }

  String _maskIdentifier(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) {
      return '000000-00-0000';
    }
    final tail = digits.substring(digits.length - 4);
    return '••••••-••-$tail';
  }
}
