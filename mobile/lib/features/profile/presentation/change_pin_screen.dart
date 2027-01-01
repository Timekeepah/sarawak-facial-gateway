import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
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
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await context.read<ProfileRepository>().changePin(
        currentPin: _currentController.text.trim(),
        newPin: _newController.text.trim(),
        newPinConfirm: _confirmController.text.trim(),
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
          constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
          child: ListView(
            padding: EdgeInsets.all(tokens.spaceXl),
            children: [
              TextField(
                controller: _currentController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'Current PIN'),
              ),
              SizedBox(height: tokens.spaceMd),
              TextField(
                controller: _newController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'New 6-digit PIN'),
              ),
              SizedBox(height: tokens.spaceMd),
              TextField(
                controller: _confirmController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'Confirm new PIN'),
              ),
              if (_error != null) ...[
                SizedBox(height: tokens.spaceSm),
                Text(
                  _error!,
                  style: TextStyle(
                    color: tokens.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (_success != null) ...[
                SizedBox(height: tokens.spaceSm),
                Text(
                  _success!,
                  style: TextStyle(
                    color: tokens.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              SizedBox(height: tokens.spaceLg),
              FilledButton(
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
