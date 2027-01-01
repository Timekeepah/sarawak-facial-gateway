import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:sfg_mobile/features/profile/data/profile_repository.dart';

class ChangePinScreen extends StatefulWidget {
  const ChangePinScreen({super.key});

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final currentPin = _currentController.text.trim();
    final newPin = _newController.text.trim();
    final confirmPin = _confirmController.text.trim();

    try {
      AuthValidators.validateChangePin(
        currentPin: currentPin,
        newPin: newPin,
        newPinConfirm: confirmPin,
      );
    } on AppFailure catch (failure) {
      setState(() {
        _error = failure.message;
        _success = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await context.read<ProfileRepository>().changePin(
        currentPin: currentPin,
        newPin: newPin,
        newPinConfirm: confirmPin,
      );
      if (!mounted) {
        return;
      }
      _currentController.clear();
      _newController.clear();
      _confirmController.clear();
      setState(() => _success = 'PIN changed successfully.');
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _error = failure.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to change the PIN.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Change PIN')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tokens.maxFormWidth),
          child: ListView(
            padding: EdgeInsets.all(tokens.spaceLg),
            children: [
              SfgLabeledField(
                label: 'Current PIN',
                fieldKey: const Key('change_pin_current_field'),
                controller: _currentController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                prefixIcon: const Icon(Icons.lock_outline),
              ),
              SizedBox(height: tokens.spaceMd),
              SfgLabeledField(
                label: 'New 6-digit PIN',
                fieldKey: const Key('change_pin_new_field'),
                controller: _newController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                prefixIcon: const Icon(Icons.pin_outlined),
              ),
              SizedBox(height: tokens.spaceMd),
              SfgLabeledField(
                label: 'Confirm new PIN',
                fieldKey: const Key('change_pin_confirm_field'),
                controller: _confirmController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                prefixIcon: const Icon(Icons.pin_outlined),
              ),
              if (_error != null) ...[
                SizedBox(height: tokens.spaceMd),
                SfgStatusBanner(
                  tone: SfgStatusTone.error,
                  message: _error!,
                  messageKey: const Key('change_pin_error_text'),
                ),
              ],
              if (_success != null) ...[
                SizedBox(height: tokens.spaceMd),
                SfgStatusBanner(
                  tone: SfgStatusTone.success,
                  message: _success!,
                ),
              ],
              SizedBox(height: tokens.spaceLg),
              FilledButton(
                key: const Key('change_pin_submit_button'),
                onPressed: _busy ? null : _submit,
                child: const Text('Update PIN'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
