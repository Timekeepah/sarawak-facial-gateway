import 'package:equatable/equatable.dart';

/// Immutable domain error surfaced by repositories and BLoCs.
class AppFailure extends Equatable implements Exception {
  const AppFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  List<Object?> get props => [message, code];

  @override
  String toString() => code == null ? message : '[$code] $message';
}
