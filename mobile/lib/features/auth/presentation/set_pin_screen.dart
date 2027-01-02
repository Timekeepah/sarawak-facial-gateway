import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/models/app_failure.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_stepper.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';
import 'package:sfg_mobile/features/auth/data/auth_validators.dart';
import 'package:sfg_mobile/features/auth/presentation/widgets/sfg_pin_dots.dart';

/// Screen 7 (Set PIN): step 4 of 5, 6 dots, 62dp `#F3F4F6` keypad keys,
/// two-step entry (enter PIN -> confirm PIN).
class SetPinScreen extends StatefulWidget {
  const SetPinScreen({super.key});

  @override
  State<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends State<SetPinScreen> {
  String _firstPin = '';
  String _confirmPin = '';
  bool _confirming = false;
  int _mismatchShakeToken = 0;
  String? _localError;

  String get _activePin => _confirming ? _confirmPin : _firstPin;

  void _appendDigit(String digit) {
    if (_activePin.length >= 6) {
      return;
    }
    setState(() {
      _localError = null;
      if (_confirming) {
        _confirmPin += digit;
      } else {
        _firstPin += digit;
      }
    });
  }

  void _backspace() {
    if (_activePin.isEmpty) {
      return;
    }
    setState(() {
      _localError = null;
      if (_confirming) {
        _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
      } else {
        _firstPin = _firstPin.substring(0, _firstPin.length - 1);
      }
    });
  }

  void _onContinue() {
    if (!_confirming) {
      if (_firstPin.length != 6) {
        return;
      }
      final ic = context.read<AuthBloc>().state.user?.icNumber ?? '';
      try {
        AuthValidators.validatePin(
          pin: _firstPin,
          pinConfirm: _firstPin,
          ic: ic,
        );
      } on AppFailure catch (failure) {
        setState(() {
          _localError = failure.message;
          _firstPin = '';
          _mismatchShakeToken++;
        });
        return;
      }
      setState(() {
        _confirming = true;
        _confirmPin = '';
        _localError = null;
      });
      return;
    }
    if (_confirmPin.length != 6) {
      return;
    }
    if (_confirmPin != _firstPin) {
      setState(() {
        _localError = 'The PIN confirmation does not match.';
        _confirmPin = '';
        _mismatchShakeToken++;
      });
      return;
    }
    context.read<AuthBloc>().add(
      AuthPinSubmitted(pin: _firstPin, pinConfirm: _confirmPin),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeLen = _activePin.length;

    return SfgDoorwayScaffold(
      headerHeight: 150,
      title: 'Set PIN',
      trailing: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.paper,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: () =>
            context.read<AuthBloc>().add(const AuthSignOutRequested()),
        child: const Text('Sign out'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SfgOnboardingStepper(currentStep: 4),
          const SizedBox(height: 20),
          Text(
            _confirming ? 'Confirm your 6-digit PIN' : 'Create a 6-digit PIN',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _confirming ? 'Enter the same six digits again.' : 'Your face identifies you at the kiosk. Your PIN says yes to every payment.',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              height: 24 / 16,
              color: AppColors.slate,
            ),
          ),
          const SizedBox(height: 24),
          // 6 PIN dots: filled = #C2410C, empty = 2.5 dp #6B7280 ring.
          SfgPinDots(
            rowKey: const Key('set_pin_dots'),
            length: activeLen,
            shakeToken: _mismatchShakeToken,
          ),
          const SizedBox(height: 16),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final error = _localError ?? state.errorMessage;
              if (error == null) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SfgStatusBanner(
                  tone: SfgStatusTone.error,
                  message: error,
                  messageKey: const Key('set_pin_error_text'),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          _PinKeypad(
            onDigit: _appendDigit,
            onBackspace: _backspace,
            onStartOver: _confirming
                ? () {
                    setState(() {
                      _confirming = false;
                      _firstPin = '';
                      _confirmPin = '';
                      _localError = null;
                    });
                    context.read<AuthBloc>().add(const AuthErrorCleared());
                  }
                : null,
          ),
          const SizedBox(height: 20),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final busy = state.status == AuthStatus.loading;
              return FilledButton(
                key: const Key('set_pin_submit_button'),
                onPressed: busy || activeLen < 6 ? null : _onContinue,
                child: Text(_confirming ? 'Save PIN' : 'Continue'),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    this.onStartOver,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        for (final row in rows) ...[
          Row(
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _KeypadButton(
                    key: Key('pin_key_${row[i]}'),
                    label: row[i],
                    onTap: () => onDigit(row[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: onStartOver != null
                  ? TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(62),
                      ),
                      onPressed: onStartOver,
                      child: const Text('Back'),
                    )
                  : const SizedBox(height: 62),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KeypadButton(
                key: const Key('pin_key_0'),
                label: '0',
                onTap: () => onDigit('0'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: AppColors.grey100,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const Key('pin_key_backspace'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: onBackspace,
                  child: const SizedBox(
                    height: 62,
                    child: Center(
                      child: SfgIcon(
                        'arrow-left',
                        size: 24,
                        color: AppColors.ink,
                        semanticLabel: 'Delete digit',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.grey100,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 62,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 26,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
