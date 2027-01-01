import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_state.dart';

class ReviewActivateScreen extends StatefulWidget {
  const ReviewActivateScreen({super.key});

  @override
  State<ReviewActivateScreen> createState() => _ReviewActivateScreenState();
}

class _ReviewActivateScreenState extends State<ReviewActivateScreen> {
  bool _acceptedTerms = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Review and activate')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
            child: BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                final user = state.user;
                return ListView(
                  padding: EdgeInsets.all(tokens.spaceXxl),
                  children: [
                    Text(
                      'Ready to activate',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    SizedBox(height: tokens.spaceSm),
                    Text(
                      'Review your account setup before turning on wallet access.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    SizedBox(height: tokens.spaceXl),
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceLg),
                        child: Column(
                          children: [
                            _ReviewRow(
                              label: 'Full name',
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
                              value: '3 poses accepted',
                            ),
                            const Divider(),
                            const _ReviewRow(
                              label: 'Payment PIN',
                              value: 'Saved and hidden',
                            ),
                            const Divider(),
                            const _ReviewRow(
                              label: 'Protection',
                              value: 'Face + PIN',
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: tokens.spaceLg),
                    Card(
                      child: CheckboxListTile(
                        key: const Key('review_terms_checkbox'),
                        value: _acceptedTerms,
                        onChanged: (value) {
                          setState(() => _acceptedTerms = value ?? false);
                        },
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          'I confirm these details and understand this is a '
                          'university prototype.',
                        ),
                      ),
                    ),
                    if (state.errorMessage != null) ...[
                      SizedBox(height: tokens.spaceMd),
                      Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    SizedBox(height: tokens.spaceXl),
                    FilledButton(
                      key: const Key('review_activate_button'),
                      onPressed: _acceptedTerms
                          ? () => context.read<AuthBloc>().add(
                              const AuthActivateRequested(),
                            )
                          : null,
                      child: const Text('Activate my account'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.grey500)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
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
