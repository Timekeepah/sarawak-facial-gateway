import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';

/// Centralized design tokens for spacing, radii, sizing, and semantic states.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.spaceXs,
    required this.spaceSm,
    required this.spaceMd,
    required this.spaceLg,
    required this.spaceXl,
    required this.spaceXxl,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusXl,
    required this.radiusPill,
    required this.headerHeight,
    required this.bottomBarHeight,
    required this.minTapTarget,
    required this.minInputHeight,
    required this.maxFormWidth,
    required this.maxFacePreviewWidth,
    required this.maxContentWidth,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.error,
    required this.errorContainer,
    required this.info,
    required this.infoContainer,
    required this.offlineBanner,
    required this.offlineBannerForeground,
    required this.disabled,
    required this.disabledContainer,
  });

  static const AppTokens standard = AppTokens(
    spaceXs: 4,
    spaceSm: 8,
    spaceMd: 16,
    spaceLg: 24,
    spaceXl: 32,
    spaceXxl: 48,
    radiusSm: 8,
    radiusMd: 12,
    radiusLg: 16,
    radiusXl: 24,
    radiusPill: 999,
    headerHeight: 64,
    bottomBarHeight: 72,
    minTapTarget: 48,
    minInputHeight: 56,
    maxFormWidth: 480,
    maxFacePreviewWidth: 420,
    maxContentWidth: 640,
    success: AppColors.green,
    successContainer: AppColors.greenSoft,
    warning: AppColors.orange900,
    warningContainer: AppColors.orange50,
    error: AppColors.red,
    errorContainer: AppColors.redSoft,
    info: AppColors.blue,
    infoContainer: AppColors.blueSoft,
    offlineBanner: AppColors.blueSoft,
    offlineBannerForeground: AppColors.blue,
    disabled: AppColors.grey700,
    disabledContainer: AppColors.grey200,
  );

  final double spaceXs;
  final double spaceSm;
  final double spaceMd;
  final double spaceLg;
  final double spaceXl;
  final double spaceXxl;

  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusXl;
  final double radiusPill;

  final double headerHeight;
  final double bottomBarHeight;
  final double minTapTarget;
  final double minInputHeight;
  final double maxFormWidth;
  final double maxFacePreviewWidth;
  final double maxContentWidth;

  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color error;
  final Color errorContainer;
  final Color info;
  final Color infoContainer;
  final Color offlineBanner;
  final Color offlineBannerForeground;
  final Color disabled;
  final Color disabledContainer;

  @override
  AppTokens copyWith({
    double? spaceXs,
    double? spaceSm,
    double? spaceMd,
    double? spaceLg,
    double? spaceXl,
    double? spaceXxl,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusXl,
    double? radiusPill,
    double? headerHeight,
    double? bottomBarHeight,
    double? minTapTarget,
    double? minInputHeight,
    double? maxFormWidth,
    double? maxFacePreviewWidth,
    double? maxContentWidth,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? error,
    Color? errorContainer,
    Color? info,
    Color? infoContainer,
    Color? offlineBanner,
    Color? offlineBannerForeground,
    Color? disabled,
    Color? disabledContainer,
  }) {
    return AppTokens(
      spaceXs: spaceXs ?? this.spaceXs,
      spaceSm: spaceSm ?? this.spaceSm,
      spaceMd: spaceMd ?? this.spaceMd,
      spaceLg: spaceLg ?? this.spaceLg,
      spaceXl: spaceXl ?? this.spaceXl,
      spaceXxl: spaceXxl ?? this.spaceXxl,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
      radiusXl: radiusXl ?? this.radiusXl,
      radiusPill: radiusPill ?? this.radiusPill,
      headerHeight: headerHeight ?? this.headerHeight,
      bottomBarHeight: bottomBarHeight ?? this.bottomBarHeight,
      minTapTarget: minTapTarget ?? this.minTapTarget,
      minInputHeight: minInputHeight ?? this.minInputHeight,
      maxFormWidth: maxFormWidth ?? this.maxFormWidth,
      maxFacePreviewWidth: maxFacePreviewWidth ?? this.maxFacePreviewWidth,
      maxContentWidth: maxContentWidth ?? this.maxContentWidth,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      offlineBanner: offlineBanner ?? this.offlineBanner,
      offlineBannerForeground:
          offlineBannerForeground ?? this.offlineBannerForeground,
      disabled: disabled ?? this.disabled,
      disabledContainer: disabledContainer ?? this.disabledContainer,
    );
  }

  @override
  AppTokens lerp(covariant ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) {
      return this;
    }
    return AppTokens(
      spaceXs: lerpDouble(spaceXs, other.spaceXs, t) ?? spaceXs,
      spaceSm: lerpDouble(spaceSm, other.spaceSm, t) ?? spaceSm,
      spaceMd: lerpDouble(spaceMd, other.spaceMd, t) ?? spaceMd,
      spaceLg: lerpDouble(spaceLg, other.spaceLg, t) ?? spaceLg,
      spaceXl: lerpDouble(spaceXl, other.spaceXl, t) ?? spaceXl,
      spaceXxl: lerpDouble(spaceXxl, other.spaceXxl, t) ?? spaceXxl,
      radiusSm: lerpDouble(radiusSm, other.radiusSm, t) ?? radiusSm,
      radiusMd: lerpDouble(radiusMd, other.radiusMd, t) ?? radiusMd,
      radiusLg: lerpDouble(radiusLg, other.radiusLg, t) ?? radiusLg,
      radiusXl: lerpDouble(radiusXl, other.radiusXl, t) ?? radiusXl,
      radiusPill: lerpDouble(radiusPill, other.radiusPill, t) ?? radiusPill,
      headerHeight:
          lerpDouble(headerHeight, other.headerHeight, t) ?? headerHeight,
      bottomBarHeight:
          lerpDouble(bottomBarHeight, other.bottomBarHeight, t) ??
          bottomBarHeight,
      minTapTarget:
          lerpDouble(minTapTarget, other.minTapTarget, t) ?? minTapTarget,
      minInputHeight:
          lerpDouble(minInputHeight, other.minInputHeight, t) ?? minInputHeight,
      maxFormWidth:
          lerpDouble(maxFormWidth, other.maxFormWidth, t) ?? maxFormWidth,
      maxFacePreviewWidth:
          lerpDouble(maxFacePreviewWidth, other.maxFacePreviewWidth, t) ??
          maxFacePreviewWidth,
      maxContentWidth:
          lerpDouble(maxContentWidth, other.maxContentWidth, t) ??
          maxContentWidth,
      success: Color.lerp(success, other.success, t) ?? success,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t) ??
          successContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
          warningContainer,
      error: Color.lerp(error, other.error, t) ?? error,
      errorContainer:
          Color.lerp(errorContainer, other.errorContainer, t) ?? errorContainer,
      info: Color.lerp(info, other.info, t) ?? info,
      infoContainer:
          Color.lerp(infoContainer, other.infoContainer, t) ?? infoContainer,
      offlineBanner:
          Color.lerp(offlineBanner, other.offlineBanner, t) ?? offlineBanner,
      offlineBannerForeground:
          Color.lerp(
            offlineBannerForeground,
            other.offlineBannerForeground,
            t,
          ) ??
          offlineBannerForeground,
      disabled: Color.lerp(disabled, other.disabled, t) ?? disabled,
      disabledContainer:
          Color.lerp(disabledContainer, other.disabledContainer, t) ??
          disabledContainer,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppTokens get tokens =>
      Theme.of(this).extension<AppTokens>() ?? AppTokens.standard;
}
