import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';

/// Screen 16 (Suspended): `suspended-door.svg`, exact contract wording, Sign out.
class SuspendedScreen extends StatelessWidget {
  const SuspendedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 150,
      title: 'Account suspended',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          const Center(
            child: SfgArt(
              'suspended-door',
              width: 200,
              semanticLabel: 'Closed door with a padlock: account suspended',
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            AuthRepository.suspendedMessage,
            key: Key('suspended_message_text'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 22,
              height: 28 / 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 36),
          FilledButton(
            key: const Key('suspended_signout_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthSignOutRequested()),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
