import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';

class SetPinScreen extends StatefulWidget {
  const SetPinScreen({super.key});

  @override
  State<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends State<SetPinScreen> {
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    context.read<AuthBloc>().add(
      AuthPinSubmitted(
        pin: _pinController.text.trim(),
        pinConfirm: _confirmController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Set payment PIN'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.white),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthSignOutRequested()),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxFormWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceLg),
              children: [
                Text(
                  'Create your 6-digit PIN',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                SizedBox(height: tokens.spaceSm),
                Text(
                  'Your face identifies you at the kiosk. Your private PIN '
                  'authorises every payment.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: tokens.spaceLg),
                SfgLabeledField(
                  label: 'Six-digit PIN',
                  fieldKey: const Key('set_pin_field'),
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  prefixIcon: const Icon(Icons.pin_outlined),
                ),
                SizedBox(height: tokens.spaceMd),
                SfgLabeledField(
                  label: 'Confirm PIN',
                  fieldKey: const Key('set_pin_confirm_field'),
                  controller: _confirmController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  onSubmitted: (_) => _submit(),
                  prefixIcon: const Icon(Icons.lock_outline),
                ),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final error = state.errorMessage;
                    if (error == null) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: EdgeInsets.only(top: tokens.spaceSm),
                      child: SfgStatusBanner(
                        tone: SfgStatusTone.error,
                        message: error,
                      ),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceLg),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final busy = state.status == AuthStatus.loading;
                    return FilledButton(
                      key: const Key('set_pin_submit_button'),
                      onPressed: busy ? null : _submit,
                      child: const Text('Save PIN and continue'),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
