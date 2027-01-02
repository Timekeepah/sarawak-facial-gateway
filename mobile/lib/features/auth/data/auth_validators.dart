import 'package:sfg_mobile/core/models/app_failure.dart';

/// Live password strength rule results shown on the Create Account screen.
class PasswordRuleChecks {
  const PasswordRuleChecks({
    required this.hasMinLength,
    required this.hasUpperAndLower,
    required this.hasNumber,
    required this.passwordsMatch,
  });

  final bool hasMinLength;
  final bool hasUpperAndLower;
  final bool hasNumber;
  final bool passwordsMatch;

  bool get allMet =>
      hasMinLength && hasUpperAndLower && hasNumber && passwordsMatch;
}

/// Shared validation and IC normalization rules matching the web citizen app
/// and `CONTRACT.md` section 5.
abstract final class AuthValidators {
  static const Set<String> blockedPins = {
    '000000',
    '111111',
    '222222',
    '333333',
    '444444',
    '555555',
    '666666',
    '777777',
    '888888',
    '999999',
    '123456',
    '654321',
    '121212',
    '123123',
  };

  /// Strips non-digits and requires exactly 12 digits.
  static String normalizeIc(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 12) {
      throw const AppFailure(
        'Enter a valid 12-digit IC number.',
        code: 'invalid_ic',
      );
    }
    return digits;
  }

  /// Converts a 12-digit IC into the internal Supabase Auth login email.
  static String internalIdentityEmail(String ic) {
    final digits = normalizeIc(ic);
    return 'ic-$digits@login.sfg.example';
  }

  /// Masks an IC number to its last 4 digits.
  static String maskIc(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) {
      return '••••••-••-••••';
    }
    final tail = digits.substring(digits.length - 4);
    return '••••••-••-$tail';
  }

  static void validateFullName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.length < 2 || trimmed.length > 120) {
      throw const AppFailure(
        'Full name must be between 2 and 120 characters.',
        code: 'invalid_name',
      );
    }
  }

  static void validateEmail(String email) {
    final trimmed = email.trim();
    final pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!pattern.hasMatch(trimmed)) {
      throw const AppFailure(
        'Enter a valid email address.',
        code: 'invalid_email',
      );
    }
  }

  static PasswordRuleChecks checkPasswordRules(
    String password,
    String passwordConfirm,
  ) {
    final hasMinLength = password.length >= 8 && password.length <= 72;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasNumber = RegExp(r'\d').hasMatch(password);
    final passwordsMatch = password.isNotEmpty && password == passwordConfirm;
    return PasswordRuleChecks(
      hasMinLength: hasMinLength,
      hasUpperAndLower: hasUpper && hasLower,
      hasNumber: hasNumber,
      passwordsMatch: passwordsMatch,
    );
  }

  static void validatePassword(String password, String passwordConfirm) {
    if (password.length < 8 || password.length > 72) {
      throw const AppFailure(
        'Password must be between 8 and 72 characters.',
        code: 'invalid_password',
      );
    }
    final checks = checkPasswordRules(password, passwordConfirm);
    if (!checks.hasUpperAndLower) {
      throw const AppFailure(
        'Password must include uppercase and lowercase letters.',
        code: 'invalid_password',
      );
    }
    if (!checks.hasNumber) {
      throw const AppFailure(
        'Password must include at least one number.',
        code: 'invalid_password',
      );
    }
    if (password != passwordConfirm) {
      throw const AppFailure(
        'Passwords do not match.',
        code: 'password_mismatch',
      );
    }
  }

  static bool isPinSafe(String pin, {String ic = ''}) {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      return false;
    }
    if (blockedPins.contains(pin)) {
      return false;
    }
    final digits = ic.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 6) {
      final yymmdd = digits.substring(0, 6);
      final ddmmyy =
          '${digits.substring(4, 6)}${digits.substring(2, 4)}${digits.substring(0, 2)}';
      if (pin == yymmdd || pin == ddmmyy) {
        return false;
      }
    }
    return true;
  }

  static void validatePin({
    required String pin,
    required String pinConfirm,
    String ic = '',
  }) {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      throw const AppFailure('Enter a six-digit PIN.', code: 'invalid_pin');
    }
    if (blockedPins.contains(pin)) {
      throw const AppFailure(
        'Choose a less predictable six-digit PIN.',
        code: 'pin_blocklisted',
      );
    }
    if (!isPinSafe(pin, ic: ic)) {
      throw const AppFailure(
        'Do not use your IC birth date as your PIN.',
        code: 'invalid_pin',
      );
    }
    if (pin != pinConfirm) {
      throw const AppFailure(
        'The PIN confirmation does not match.',
        code: 'pin_mismatch',
      );
    }
  }

  /// Validates a Change PIN request strictly on-device before calling any RPC.
  static void validateChangePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirm,
    String ic = '',
  }) {
    final current = currentPin.trim();
    final next = newPin.trim();
    final confirm = newPinConfirm.trim();
    if (current.isEmpty || !RegExp(r'^\d{6}$').hasMatch(current)) {
      throw const AppFailure(
        'Enter your current six-digit PIN.',
        code: 'invalid_current_pin',
      );
    }
    if (confirm.isEmpty) {
      throw const AppFailure(
        'Confirm your new six-digit PIN.',
        code: 'pin_mismatch',
      );
    }
    validatePin(pin: next, pinConfirm: confirm, ic: ic);
    if (current == next) {
      throw const AppFailure(
        'Your new PIN must be different from the current PIN.',
        code: 'pin_unchanged',
      );
    }
  }
}
