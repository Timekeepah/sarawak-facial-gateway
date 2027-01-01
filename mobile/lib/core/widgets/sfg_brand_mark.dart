import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';

/// Compact SFG monogram mark mirroring the web citizen app brand square.
class SfgBrandMark extends StatelessWidget {
  const SfgBrandMark({super.key, this.size = 44, this.inverted = false});

  final double size;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: inverted ? AppColors.white : AppColors.orange800,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Text(
        'SFG',
        style: TextStyle(
          color: inverted ? AppColors.orange800 : AppColors.white,
          fontSize: size * 0.29,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}
