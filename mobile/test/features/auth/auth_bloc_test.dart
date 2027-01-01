import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/auth/data/fake_auth_repository.dart';

void main() {
  group('AuthBloc', () {
    late FakeAuthRepository repository;

    setUp(() {
      repository = FakeAuthRepository();
    });

    tearDown(() {
      repository.dispose();
    });

    blocTest<AuthBloc, AuthState>(
      'emits unauthenticated when no session exists',
      build: () => AuthBloc(authRepository: repository),
      act: (bloc) => bloc.add(const AuthSessionRequested()),
      expect: () => const [AuthState.unauthenticated()],
    );

    blocTest<AuthBloc, AuthState>(
      'emits loading then authenticated on valid sign in',
      build: () => AuthBloc(authRepository: repository),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(
          identifier: '000000-00-0001',
          password: 'demo-password',
        ),
      ),
      expect: () => const [
        AuthState.loading(),
        AuthState.authenticated(
          AuthUser(
            id: 'demo-citizen-001',
            displayName: 'Demo Citizen',
            icNumberMasked: '••••••-••-0001',
          ),
        ),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits validation error when identifier is blank',
      build: () => AuthBloc(authRepository: repository),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(identifier: '   ', password: 'demo-password'),
      ),
      expect: () => const [
        AuthState.loading(),
        AuthState.unauthenticated(
          errorMessage: 'Enter your IC number to continue.',
        ),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'registers a demo user and signs them out cleanly',
      build: () => AuthBloc(authRepository: repository),
      act: (bloc) async {
        bloc.add(
          const AuthRegisterRequested(
            fullName: 'Test Citizen',
            identifier: '000000-00-0099',
            password: 'demo-password',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(const AuthSignOutRequested());
      },
      expect: () => const [
        AuthState.loading(),
        AuthState.authenticated(
          AuthUser(
            id: 'demo-citizen-001',
            displayName: 'Test Citizen',
            icNumberMasked: '••••••-••-0099',
          ),
        ),
        AuthState.unauthenticated(),
      ],
    );
  });
}
