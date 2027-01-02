import 'package:material_ui/material_ui.dart';

/// Brand and semantic color tokens matching `BUILDER_NOTE.md` ("receding doorways").
///
/// Rule for orange: white on [door] (`#EA580C`) is 3.56:1 — large text only
/// (`>= 19 dp` bold). Small text sits on [paper] or [tint]/[tintSoft] using
/// [ink], [slate], or [lintel] (all >= 4.5:1).
abstract final class AppColors {
  /// Header background, primary button fill, and face-scan corner brackets (`#EA580C`).
  static const Color door = Color(0xFFEA580C);

  /// Links, small headings, active tab icon & label, step circle, selected chip,
  /// and icon colour on tint (`#C2410C`, 5.18:1 on white).
  static const Color lintel = Color(0xFFC2410C);

  /// Door step and shadow in illustrations only (`#9A3412`).
  static const Color lintelDark = Color(0xFF9A3412);

  /// Icon circles, active tab pill, and avatar frame (`#FFEDD5`).
  static const Color tint = Color(0xFFFFEDD5);

  /// Selected list row, offline banner, and stylised map background (`#FFF7ED`).
  static const Color tintSoft = Color(0xFFFFF7ED);

  /// Banner border and disabled button fill (`#FED7AA`).
  static const Color peach = Color(0xFFFED7AA);

  /// Pages and overlapping content sheets (`#FFFFFF`).
  static const Color paper = Color(0xFFFFFFFF);

  /// Primary text (`#171717`, 17.93:1 on white).
  static const Color ink = Color(0xFF171717);

  /// Secondary text and inactive icons (`#4B5563`, 7.56:1 on white).
  static const Color slate = Color(0xFF4B5563);

  /// Placeholder text and field/chip/step borders (`#6B7280`, 4.83:1 on white).
  static const Color grey500 = Color(0xFF6B7280);

  /// Hairline divider and card edges (`#D1D5DB`).
  static const Color grey300 = Color(0xFFD1D5DB);

  /// Bottom tab top rule and subtle edges (`#E5E7EB`).
  static const Color grey200 = Color(0xFFE5E7EB);

  /// Keypad key background (`#F3F4F6`).
  static const Color grey100 = Color(0xFFF3F4F6);

  /// Top-up amount and done state (`#047857`, 5.48:1 on white).
  static const Color green = Color(0xFF047857);

  /// Success status chip container (`#ECFDF5`, 5.21:1 with [green]).
  static const Color greenSoft = Color(0xFFECFDF5);

  /// Sign-out action and error text (`#B91C1C`, 6.47:1 on white).
  static const Color red = Color(0xFFB91C1C);

  /// Error banner container (`#FEF2F2`, 5.91:1 with [red]).
  static const Color redSoft = Color(0xFFFEF2F2);

  /// User position dot on map and info accent (`#1D4ED8`).
  static const Color blue = Color(0xFF1D4ED8);

  /// Soft info container (`#EFF6FF`).
  static const Color blueSoft = Color(0xFFEFF6FF);

  // Compatibility aliases kept for existing references across screens/tests.
  static const Color orange900 = lintelDark;
  static const Color orange800 = lintel;
  static const Color orange600 = door;
  static const Color orange500 = Color(0xFFF97316);
  static const Color orange200 = peach;
  static const Color orange100 = tint;
  static const Color orange50 = tintSoft;
  static const Color white = paper;
  static const Color grey700 = slate;
}
