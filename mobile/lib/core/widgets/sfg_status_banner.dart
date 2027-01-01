import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';

enum SfgStatusTone { success, warning, error, info, offline }

/// Status callout that always pairs words with an icon (never colour alone).
class SfgStatusBanner extends StatelessWidget {
  const SfgStatusBanner({
    super.key,
    required this.tone,
    required this.message,
    this.icon,
    this.svgIcon,
    this.messageKey,
    this.trailing,
    this.showProgress = false,
  });

  final SfgStatusTone tone;
  final String message;
  final IconData? icon;
  final String? svgIcon;
  final Key? messageKey;
  final Widget? trailing;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (bg, border, fg, textColor, defaultSvg) = switch (tone) {
      SfgStatusTone.success => (
        AppColors.greenSoft,
        AppColors.green.withValues(alpha: 0.25),
        AppColors.green,
        AppColors.green,
        'check-circle',
      ),
      SfgStatusTone.warning => (
        AppColors.tintSoft,
        AppColors.peach,
        AppColors.lintel,
        AppColors.ink,
        'alert',
      ),
      SfgStatusTone.error => (
        AppColors.redSoft,
        AppColors.red.withValues(alpha: 0.25),
        AppColors.red,
        AppColors.red,
        'alert',
      ),
      SfgStatusTone.info => (
        AppColors.tintSoft,
        AppColors.peach,
        AppColors.lintel,
        AppColors.ink,
        'info',
      ),
      SfgStatusTone.offline => (
        AppColors.tintSoft,
        AppColors.peach,
        AppColors.lintel,
        AppColors.ink,
        'offline',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showProgress)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
            )
          else if (svgIcon != null)
            SfgIcon(svgIcon!, size: 18, color: fg)
          else if (icon != null)
            Icon(icon, color: fg, size: 18)
          else
            SfgIcon(defaultSvg, size: 18, color: fg),
          SizedBox(width: tokens.spaceSm),
          Expanded(
            child: Text(
              message,
              key: messageKey,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ),
          if (trailing != null) ...[SizedBox(width: tokens.spaceSm), trailing!],
        ],
      ),
    );
  }
}

/// Consistent loading, empty, and error state view for list screens.
class SfgListStateView extends StatelessWidget {
  const SfgListStateView.loading({super.key, this.message = 'Loading...'})
    : _mode = _ListStateMode.loading,
      icon = null,
      artName = null,
      subtitle = null,
      actionLabel = null,
      onAction = null,
      messageKey = null;

  const SfgListStateView.empty({
    super.key,
    required this.message,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.artName,
    this.messageKey,
    this.actionLabel,
    this.onAction,
  }) : _mode = _ListStateMode.empty;

  const SfgListStateView.error({
    super.key,
    required this.message,
    this.subtitle,
    this.icon = Icons.error_outline,
    this.artName,
    this.messageKey,
    this.actionLabel = 'Retry',
    this.onAction,
  }) : _mode = _ListStateMode.error;

  final _ListStateMode _mode;
  final String message;
  final String? subtitle;
  final IconData? icon;
  final String? artName;
  final Key? messageKey;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final color = switch (_mode) {
      _ListStateMode.loading => AppColors.lintel,
      _ListStateMode.empty => AppColors.slate,
      _ListStateMode.error => AppColors.red,
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_mode == _ListStateMode.loading)
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3, color: color),
              )
            else if (artName != null)
              SfgArt(artName!, width: 200)
            else
              Icon(icon, color: color, size: 40),
            const SizedBox(height: 16),
            Text(
              message,
              key: messageKey,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: artName != null ? 26 : 18,
                color: _mode == _ListStateMode.error
                    ? AppColors.red
                    : AppColors.ink,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.slate),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ListStateMode { loading, empty, error }
