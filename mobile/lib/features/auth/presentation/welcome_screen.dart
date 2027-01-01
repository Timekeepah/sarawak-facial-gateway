import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tokens.maxFormWidth),
            child: ListView(
              padding: EdgeInsets.all(tokens.spaceLg),
              children: [
                Container(
                  padding: EdgeInsets.all(tokens.spaceLg),
                  decoration: BoxDecoration(
                    color: AppColors.orange900,
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SfgBrandMark(size: 56, inverted: true),
                      SizedBox(height: tokens.spaceLg),
                      const Text(
                        'SARAWAK FACIAL GATEWAY',
                        style: TextStyle(
                          color: AppColors.orange50,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                      SizedBox(height: tokens.spaceSm),
                      const Text(
                        'Your wallet, identified by face and protected by PIN.',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'Check your balance, browse nearby kiosks, save receipts '
                  'offline, and manage your account in one place.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                SizedBox(height: tokens.spaceLg),
                FilledButton(
                  key: const Key('welcome_login_button'),
                  onPressed: () => context.go('/login'),
                  child: const Text('Log in'),
                ),
                SizedBox(height: tokens.spaceMd),
                OutlinedButton(
                  key: const Key('welcome_register_button'),
                  onPressed: () => context.go('/register'),
                  child: const Text('Create an account'),
                ),
                SizedBox(height: tokens.spaceLg),
                Text(
                  'University prototype. Top-ups are simulated and no bank or '
                  'government identity system is connected.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
