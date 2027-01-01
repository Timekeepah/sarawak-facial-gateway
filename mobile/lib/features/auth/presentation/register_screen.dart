import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_stepper.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';

/// Screen 4 (Sign-up step 1, "Your details"): one scrolling page with 5-step
/// stepper, 5 fields, 4 live password ticks, and button disabled until all 4 met.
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

  void _goWelcome() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/welcome');
    }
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
    final rules = AuthValidators.checkPasswordRules(
      _passwordController.text,
      _confirmController.text,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goWelcome();
        }
      },
      child: SfgDoorwayScaffold(
        headerHeight: 150,
        title: 'Your details',
        backKey: const Key('register_back_button'),
        onBack: _goWelcome,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SfgOnboardingStepper(currentStep: 1),
            const SizedBox(height: 20),
            const Text(
              'Use your legal details. Your 12-digit IC becomes your '
              'private login identifier.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                height: 24 / 16,
                color: AppColors.slate,
              ),
            ),
            const SizedBox(height: 20),
            SfgLabeledField(
              label: 'Full legal name',
              fieldKey: const Key('register_name_field'),
              controller: _nameController,
              textInputAction: TextInputAction.next,
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('tab-profile', size: 22, color: AppColors.slate),
              ),
            ),
            const SizedBox(height: 16),
            SfgLabeledField(
              label: 'Email',
              fieldKey: const Key('register_email_field'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('mail', size: 22, color: AppColors.slate),
              ),
            ),
            const SizedBox(height: 16),
            SfgLabeledField(
              label: 'IC number',
              fieldKey: const Key('register_ic_field'),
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
              fieldKey: const Key('register_password_field'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('lock', size: 22, color: AppColors.slate),
              ),
              suffixIcon: TextButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                child: Text(_obscurePassword ? 'Show' : 'Hide'),
              ),
            ),
            const SizedBox(height: 16),
            SfgLabeledField(
              label: 'Confirm password',
              fieldKey: const Key('register_confirm_password_field'),
              controller: _confirmController,
              obscureText: _obscureConfirm,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (rules.allMet) {
                  _submit();
                }
              },
              prefixIcon: const Padding(
                padding: EdgeInsets.all(14),
                child: SfgIcon('lock', size: 22, color: AppColors.slate),
              ),
              suffixIcon: TextButton(
                onPressed: () {
                  setState(() => _obscureConfirm = !_obscureConfirm);
                },
                child: Text(_obscureConfirm ? 'Show' : 'Hide'),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.grey100,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PasswordRuleRow(
                    rowKey: const Key('pw_rule_length'),
                    label: '8 to 72 characters',
                    met: rules.hasMinLength,
                  ),
                  const SizedBox(height: 10),
                  _PasswordRuleRow(
                    rowKey: const Key('pw_rule_case'),
                    label: 'Upper and lower case',
                    met: rules.hasUpperAndLower,
                  ),
                  const SizedBox(height: 10),
                  _PasswordRuleRow(
                    rowKey: const Key('pw_rule_number'),
                    label: 'At least one number',
                    met: rules.hasNumber,
                  ),
                  const SizedBox(height: 10),
                  _PasswordRuleRow(
                    rowKey: const Key('pw_rule_match'),
                    label: 'Passwords match',
                    met: rules.passwordsMatch,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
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
                    messageKey: const Key('register_error_text'),
                  ),
                );
              },
            ),
            BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                final isLoading = state.status == AuthStatus.loading;
                return FilledButton(
                  key: const Key('register_submit_button'),
                  onPressed: isLoading || !rules.allMet ? null : _submit,
                  child: const Text('Create account and continue'),
                );
              },
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.go('/login'),
              child: const Text('Already have an account? Log in'),
            ),
          ],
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
    final color = met ? AppColors.green : AppColors.slate;
    return Row(
      key: rowKey,
      children: [
        if (met)
          Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.green,
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.check, size: 14, color: AppColors.paper),
          )
        else
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.grey500, width: 1.5),
            ),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: color,
              fontWeight: met ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
