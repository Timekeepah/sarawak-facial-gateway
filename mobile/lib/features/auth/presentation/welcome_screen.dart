import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/features/auth/presentation/widgets/hero_doorway_widget.dart';

/// Screen 2 (Welcome): orange top with animated doorway, overlapping white sheet.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: Column(
          children: [
            Container(
              width: double.infinity,
              height: 330 + topInset,
              color: AppColors.door,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ExcludeSemantics(
                    child: CustomPaint(painter: SfgHeaderArchesPainter()),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, topInset + 16, 20, 36),
                    child: const Center(
                      child: SizedBox(width: 228, child: HeroDoorwayWidget()),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Transform.translate(
                offset: const Offset(0, -28),
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Pay with your face and your PIN.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 26,
                                height: 30 / 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.65,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 28),
                            FilledButton(
                              key: const Key('welcome_register_button'),
                              onPressed: () => context.push('/register'),
                              child: const Text('Create account'),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              key: const Key('welcome_login_button'),
                              onPressed: () => context.go('/login'),
                              child: const Text('Log in'),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Face scan needs your consent. A PIN is always required.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                height: 18 / 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.slate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
