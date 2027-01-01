import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';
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

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceXxl),
              children: [
                Container(
                  padding: EdgeInsets.all(tokens.spaceXxl),
                  decoration: BoxDecoration(
                    color: AppColors.orange600,
                    borderRadius: BorderRadius.circular(tokens.radiusXl),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: tokens.spaceXl),
                      Text(
                        'CITIZEN ACCESS',
                        style: TextStyle(
                          color: AppColors.yellow.withValues(alpha: 0.95),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: tokens.spaceSm),
                      const Text(
                        'Your family wallet, ready when you are.',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceXxl),
                Text(
                  'Log in',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                SizedBox(height: tokens.spaceXs),
                Text(
                  'Enter your registered 12-digit IC number and password.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: tokens.spaceLg),
                TextField(
                  key: const Key('login_ic_field'),
                  controller: _icController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'IC number',
                    hintText: '000000-00-0000',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                TextField(
                  key: const Key('login_password_field'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: TextButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      child: Text(_obscurePassword ? 'Show' : 'Hide'),
                    ),
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final error = state.errorMessage;
                    if (error == null) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: EdgeInsets.only(bottom: tokens.spaceMd),
                      child: Container(
                        padding: EdgeInsets.all(tokens.spaceMd),
                        decoration: BoxDecoration(
                          color: tokens.errorContainer,
                          borderRadius: BorderRadius.circular(tokens.radiusMd),
                          border: Border(
                            left: BorderSide(color: tokens.error, width: 4),
                          ),
                        ),
                        child: Text(
                          error,
                          key: const Key('login_error_text'),
                          style: TextStyle(
                            color: tokens.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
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
