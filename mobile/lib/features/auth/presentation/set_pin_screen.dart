import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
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
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthSignOutRequested()),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceXxl),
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
                SizedBox(height: tokens.spaceXl),
                TextField(
                  key: const Key('set_pin_field'),
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: 'Six-digit PIN',
                    prefixIcon: Icon(Icons.pin_outlined),
                  ),
                ),
                SizedBox(height: tokens.spaceMd),
                TextField(
                  key: const Key('set_pin_confirm_field'),
                  controller: _confirmController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Confirm PIN',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final error = state.errorMessage;
                    if (error == null) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: EdgeInsets.only(top: tokens.spaceSm),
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
                          style: const TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                SizedBox(height: tokens.spaceXl),
                FilledButton(
                  key: const Key('set_pin_submit_button'),
                  onPressed: _submit,
                  child: const Text('Save PIN and continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
