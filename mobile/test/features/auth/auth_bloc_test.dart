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
      'emits exact invalid credentials message on wrong password',
      build: () => AuthBloc(
        authRepository: FakeAuthRepository(
          seededAccounts: {
            '000000000001': (
              password: 'correct-password',
              user: const AuthUser(
                id: 'u-1',
                displayName: 'Demo Citizen',
                icNumber: '000000000001',
                icNumberMasked: '••••••-••-0001',
                accountState: AccountState.active,
              ),
            ),
          },
        ),
      ),
      act: (bloc) => bloc.add(
        const AuthSignInRequested(
          identifier: '000000-00-0001',
          password: 'wrong-password',
        ),
      ),
      expect: () => const [
        AuthState.loading(),
        AuthState.unauthenticated(
          errorMessage: 'IC number or password is incorrect.',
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

    test(
      'registers at pending_face and keeps session across app restart',
      () async {
        final user = await repository.register(
          fullName: 'Test Citizen',
          email: 'test@example.invalid',
          identifier: '950101-13-0099',
          password: 'demo-password-1',
          passwordConfirm: 'demo-password-1',
        );
        expect(user.accountState, AccountState.pendingFace);

        // Simulate app restart and verify session restores cleanly.
        repository.simulateRestart();
        final restored = await repository.restoreSession();
        expect(restored, isNotNull);
        expect(restored!.id, user.id);
        expect(restored.accountState, AccountState.pendingFace);
      },
    );

    blocTest<AuthBloc, AuthState>(
      'registers a user and signs them out cleanly',
      build: () => AuthBloc(authRepository: repository),
      act: (bloc) async {
        bloc.add(
          const AuthRegisterRequested(
            fullName: 'Test Citizen',
            email: 'test@example.invalid',
            identifier: '950101-13-0099',
            password: 'demo-password-1',
            passwordConfirm: 'demo-password-1',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        bloc.add(const AuthSignOutRequested());
      },
      verify: (bloc) {
        expect(bloc.state, const AuthState.unauthenticated());
      },
    );
  });
}
