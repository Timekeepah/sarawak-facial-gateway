import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_stepper.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';

/// Screen 13 (Sign-up, Review — step 5 of 5).
class ReviewActivateScreen extends StatefulWidget {
  const ReviewActivateScreen({super.key});

  @override
  State<ReviewActivateScreen> createState() => _ReviewActivateScreenState();
}

class _ReviewActivateScreenState extends State<ReviewActivateScreen> {
  bool _acceptedTerms = false;

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 150,
      title: 'Review',
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final user = state.user;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SfgOnboardingStepper(currentStep: 5),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      _ReviewRow(
                        label: 'Name',
                        value: user?.displayName ?? '—',
                      ),
                      const Divider(),
                      _ReviewRow(
                        label: 'IC number',
                        value: user?.icNumberMasked ?? '—',
                      ),
                      const Divider(),
                      const _ReviewRow(
                        label: 'Face enrolment',
                        value: '3 positions accepted',
                      ),
                      const Divider(),
                      const _ReviewRow(
                        label: 'Payment PIN',
                        value: 'Created and hidden',
                      ),
                      const Divider(),
                      const _ReviewRow(label: 'Pays with', value: 'Face + PIN'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              InkWell(
                key: const Key('review_terms_checkbox'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _acceptedTerms = !_acceptedTerms),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: Checkbox(
                          value: _acceptedTerms,
                          onChanged: (value) {
                            setState(() => _acceptedTerms = value ?? false);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'I confirm these details are correct.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (state.errorMessage != null) ...[
                const SizedBox(height: 16),
                SfgStatusBanner(
                  tone: SfgStatusTone.error,
                  message: state.errorMessage!,
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('review_activate_button'),
                onPressed: _acceptedTerms
                    ? () => context.read<AuthBloc>().add(
                        const AuthActivateRequested(),
                      )
                    : null,
                child: const Text('Activate account'),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  key: const Key('review_signout_button'),
                  onPressed: () => context.read<AuthBloc>().add(
                    const AuthSignOutRequested(),
                  ),
                  child: const Text(
                    'Sign out',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.red,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: AppColors.slate,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
