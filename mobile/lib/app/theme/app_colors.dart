import 'package:material_ui/material_ui.dart';

/// Brand and semantic color tokens shared with the SFG web admin.
///
/// Every foreground/background pair documented below passes WCAG AA (4.5:1).
abstract final class AppColors {
  /// Header background, pressed primary, links, secondary buttons, and
  /// selected/pending/warning foreground.
  static const Color orange900 = Color(0xFF9A3412);

  /// Primary button background (white text on `#C2410C` passes 4.5:1).
  static const Color orange800 = Color(0xFFC2410C);

  /// Decoration only — never place white text on `#EA580C`.
  static const Color orange600 = Color(0xFFEA580C);

  /// Decoration only — never place white text on `#F97316`.
  static const Color orange500 = Color(0xFFF97316);

  /// Soft decorative border tint.
  static const Color orange100 = Color(0xFFFFEDD5);

  /// Selected, pending, and warning container background.
  static const Color orange50 = Color(0xFFFFF7ED);

  /// Cards and inverted text/icons on dark surfaces.
  static const Color white = Color(0xFFFFFFFF);

  /// Main text (`#171717`).
  static const Color ink = Color(0xFF171717);

  /// Secondary text and disabled foreground (`#4B5563`).
  static const Color grey700 = Color(0xFF4B5563);

  /// Input border (`#6B7280`).
  static const Color grey500 = Color(0xFF6B7280);

  /// Divider and hairline card border (`#D1D5DB`).
  static const Color grey300 = Color(0xFFD1D5DB);

  /// Disabled container background (`#E5E7EB`).
  static const Color grey200 = Color(0xFFE5E7EB);

  /// Default page background (`#F3F4F6`).
  static const Color grey100 = Color(0xFFF3F4F6);

  /// Success foreground (`#047857`) on [greenSoft].
  static const Color green = Color(0xFF047857);

  /// Success container (`#ECFDF5`).
  static const Color greenSoft = Color(0xFFECFDF5);

  /// Error foreground (`#B91C1C`) on [redSoft].
  static const Color red = Color(0xFFB91C1C);

  /// Error container (`#FEF2F2`).
  static const Color redSoft = Color(0xFFFEF2F2);

  /// Offline and information foreground (`#1D4ED8`) on [blueSoft].
  static const Color blue = Color(0xFF1D4ED8);

  /// Offline and information container (`#EFF6FF`).
  static const Color blueSoft = Color(0xFFEFF6FF);
}
