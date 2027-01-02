import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';

/// Screen 3 (Log in): flat `#EA580C` header 200, back arrow -> Welcome, white sheet.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _icController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _icController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    context.read<AuthBloc>().add(
      AuthSignInRequested(
        identifier: _icController.text,
        password: _passwordController.text,
      ),
    );
  }

  void _goWelcome() {
    context.go('/welcome');
  }

  void _showForgotPasswordSheet() {
    showModalBottomSheet<void>(
      context: context,
      barrierColor: const Color(0x99171717),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  SfgIcon('info', size: 24, color: AppColors.lintel),
                  SizedBox(width: 8),
                  Text(
                    'Forgot password',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Password reset is not available yet. Ask SFG counter staff '
                'for help with your account.',
                key: Key('forgot_password_sheet_text'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  height: 24 / 16,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goWelcome();
        }
      },
      child: SfgDoorwayScaffold(
        headerHeight: 200,
        title: 'Log in',
        backKey: const Key('login_back_button'),
        onBack: _goWelcome,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter your registered IC number and password.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                height: 24 / 16,
                color: AppColors.slate,
              ),
            ),
            const SizedBox(height: 20),
            SfgLabeledField(
              label: 'IC number',
              fieldKey: const Key('login_ic_field'),
              controller: _icController,
              hintText: '000000-00-0000',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('id-card', size: 22, color: AppColors.slate),
              ),
            ),
            const SizedBox(height: 16),
            SfgLabeledField(
              label: 'Password',
              fieldKey: const Key('login_password_field'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('lock', size: 22, color: AppColors.slate),
              ),
              suffixIcon: TextButton(
                key: const Key('login_password_toggle'),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                child: Text(_obscurePassword ? 'Show' : 'Hide'),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('login_forgot_password_button'),
                onPressed: _showForgotPasswordSheet,
                child: const Text('Forgot password?'),
              ),
            ),
            BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                final error = state.errorMessage;
                if (error == null) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SfgStatusBanner(
                    tone: SfgStatusTone.error,
                    message: error,
                    messageKey: const Key('login_error_text'),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                final isLoading = state.status == AuthStatus.loading;
                return FilledButton(
                  key: const Key('login_submit_button'),
                  onPressed: isLoading ? null : _submit,
                  child: isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.paper,
                          ),
                        )
                      : const Text('Log in'),
                );
              },
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.go('/register'),
              child: const Text('Create an account'),
            ),
          ],
        ),
      ),
    );
  }
}
