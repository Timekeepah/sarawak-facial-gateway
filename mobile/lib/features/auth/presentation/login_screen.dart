import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';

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

  void _showForgotPasswordSheet() {
    final tokens = context.tokens;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceLg,
            tokens.spaceSm,
            tokens.spaceLg,
            tokens.spaceLg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.help_outline,
                    color: AppColors.orange900,
                    size: 24,
                  ),
                  SizedBox(width: tokens.spaceSm),
                  Text(
                    'Forgot password',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ],
              ),
              SizedBox(height: tokens.spaceMd),
              Text(
                'Password reset is not available yet. Ask SFG counter staff '
                'for help with your account.',
                key: const Key('forgot_password_sheet_text'),
                style: Theme.of(sheetContext).textTheme.bodyLarge,
              ),
              SizedBox(height: tokens.spaceLg),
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
    final tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxFormWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceLg),
              children: [
                Container(
                  padding: EdgeInsets.all(tokens.spaceLg),
                  decoration: BoxDecoration(
                    color: AppColors.orange900,
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          SfgBrandMark(inverted: true),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Sarawak Facial Gateway',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: tokens.spaceLg),
                      const Text(
                        'WELCOME BACK',
                        style: TextStyle(
                          color: AppColors.orange50,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                      SizedBox(height: tokens.spaceXs),
                      const Text(
                        'Log in',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'Enter your registered IC number and password.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                SizedBox(height: tokens.spaceLg),
                SfgLabeledField(
                  label: 'IC number',
                  fieldKey: const Key('login_ic_field'),
                  controller: _icController,
                  hintText: '000000-00-0000',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'Password',
                  fieldKey: const Key('login_password_field'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  prefixIcon: const Icon(Icons.lock_outline),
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
                      padding: EdgeInsets.only(bottom: tokens.spaceMd),
                      child: SfgStatusBanner(
                        tone: SfgStatusTone.error,
                        message: error,
                        messageKey: const Key('login_error_text'),
                      ),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceSm),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final isLoading = state.status == AuthStatus.loading;
                    return FilledButton(
                      key: const Key('login_submit_button'),
                      onPressed: isLoading ? null : _submit,
                      child: isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Text('Log in'),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceMd),
                TextButton(
                  onPressed: () => context.go('/register'),
                  child: const Text('Create an account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
