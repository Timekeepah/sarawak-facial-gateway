import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _icController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
    _confirmController.addListener(_onPasswordChanged);
  }

  void _onPasswordChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _confirmController.removeListener(_onPasswordChanged);
    _nameController.dispose();
    _emailController.dispose();
    _icController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    context.read<AuthBloc>().add(
      AuthRegisterRequested(
        fullName: _nameController.text,
        email: _emailController.text,
        identifier: _icController.text,
        password: _passwordController.text,
        passwordConfirm: _confirmController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final rules = AuthValidators.checkPasswordRules(
      _passwordController.text,
      _confirmController.text,
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/welcome'),
        ),
        title: const Text('Create account'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxFormWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceLg),
              children: [
                Text(
                  'Your details',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Use your legal details. Your 12-digit IC becomes your '
                  'private login identifier.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: tokens.spaceLg),
                SfgLabeledField(
                  label: 'Full legal name',
                  fieldKey: const Key('register_name_field'),
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'Email',
                  fieldKey: const Key('register_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.email_outlined),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'IC number',
                  fieldKey: const Key('register_ic_field'),
                  controller: _icController,
                  hintText: '000000-00-0000',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'Password',
                  fieldKey: const Key('register_password_field'),
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: TextButton(
                    onPressed: () {
                      setState(() => _obscurePassword = !_obscurePassword);
                    },
                    child: Text(_obscurePassword ? 'Show' : 'Hide'),
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'Confirm password',
                  fieldKey: const Key('register_confirm_password_field'),
                  controller: _confirmController,
                  obscureText: _obscureConfirm,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  prefixIcon: const Icon(Icons.lock_reset_outlined),
                  suffixIcon: TextButton(
                    onPressed: () {
                      setState(() => _obscureConfirm = !_obscureConfirm);
                    },
                    child: Text(_obscureConfirm ? 'Show' : 'Hide'),
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PasswordRuleRow(
                          rowKey: const Key('pw_rule_length'),
                          label: '8+ characters',
                          met: rules.hasMinLength,
                        ),
                        SizedBox(height: tokens.spaceSm),
                        _PasswordRuleRow(
                          rowKey: const Key('pw_rule_case'),
                          label: 'Uppercase and lowercase',
                          met: rules.hasUpperAndLower,
                        ),
                        SizedBox(height: tokens.spaceSm),
                        _PasswordRuleRow(
                          rowKey: const Key('pw_rule_number'),
                          label: 'At least one number',
                          met: rules.hasNumber,
                        ),
                        SizedBox(height: tokens.spaceSm),
                        _PasswordRuleRow(
                          rowKey: const Key('pw_rule_match'),
                          label: 'Passwords match',
                          met: rules.passwordsMatch,
                        ),
                      ],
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
                      child: SfgStatusBanner(
                        tone: SfgStatusTone.error,
                        message: error,
                        messageKey: const Key('register_error_text'),
                      ),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceSm),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final isLoading = state.status == AuthStatus.loading;
                    return FilledButton(
                      key: const Key('register_submit_button'),
                      onPressed: isLoading ? null : _submit,
                      child: const Text('Create account and continue'),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceMd),
                TextButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Already have an account? Log in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordRuleRow extends StatelessWidget {
  const _PasswordRuleRow({
    required this.rowKey,
    required this.label,
    required this.met,
  });

  final Key rowKey;
  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = met ? tokens.success : AppColors.grey700;
    return Row(
      key: rowKey,
      children: [
        Icon(
          met ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: color,
        ),
        SizedBox(width: tokens.spaceSm),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: met ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
