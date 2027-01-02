import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';

/// Screen 1 (Intro): flat `#EA580C`, wordmark, `hero-doorway`, and tagline.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: const Scaffold(
        backgroundColor: AppColors.door,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Sarawak Facial Gateway',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.paper,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      height: 24 / 19,
                    ),
                  ),
                  SizedBox(height: 36),
                  SfgArt(
                    'hero-doorway',
                    width: 252,
                    semanticLabel: 'Doorway with a face in the opening and six PIN dots on the step',
                  ),
                  SizedBox(height: 36),
                  Text(
                    'Your face opens the door.\nYour PIN says yes.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.paper,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 38 / 32,
                      letterSpacing: -0.9,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
