import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: AppColors.orange900,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SfgBrandMark(size: 72, inverted: true),
            SizedBox(height: tokens.spaceLg),
            const Text(
              'Sarawak Facial Gateway',
              style: TextStyle(
                color: AppColors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: tokens.spaceLg),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
