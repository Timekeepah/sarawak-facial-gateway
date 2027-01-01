import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';

enum SfgStatusTone { success, warning, error, info }

/// Status callout that always pairs words with an icon (never colour alone).
class SfgStatusBanner extends StatelessWidget {
  const SfgStatusBanner({
    super.key,
    required this.tone,
    required this.message,
    this.icon,
    this.messageKey,
    this.trailing,
    this.showProgress = false,
  });

  final SfgStatusTone tone;
  final String message;
  final IconData? icon;
  final Key? messageKey;
  final Widget? trailing;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (bg, fg, defaultIcon) = switch (tone) {
      SfgStatusTone.success => (
        tokens.successContainer,
        tokens.success,
        Icons.check_circle_outline,
      ),
      SfgStatusTone.warning => (
        tokens.warningContainer,
        tokens.warning,
        Icons.warning_amber_rounded,
      ),
      SfgStatusTone.error => (
        tokens.errorContainer,
        tokens.error,
        Icons.error_outline,
      ),
      SfgStatusTone.info => (
        tokens.infoContainer,
        tokens.info,
        Icons.info_outline,
      ),
    };

    return Container(
      padding: EdgeInsets.all(tokens.spaceMd),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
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
          else
            Icon(icon ?? defaultIcon, color: fg, size: 20),
          SizedBox(width: tokens.spaceSm),
          Expanded(
            child: Text(
              message,
              key: messageKey,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: fg, fontWeight: FontWeight.w600),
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
      actionLabel = null,
      onAction = null,
      messageKey = null;

  const SfgListStateView.empty({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.messageKey,
    this.actionLabel,
    this.onAction,
  }) : _mode = _ListStateMode.empty;

  const SfgListStateView.error({
    super.key,
    required this.message,
    this.icon = Icons.error_outline,
    this.messageKey,
    this.actionLabel = 'Retry',
    this.onAction,
  }) : _mode = _ListStateMode.error;

  final _ListStateMode _mode;
  final String message;
  final IconData? icon;
  final Key? messageKey;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = switch (_mode) {
      _ListStateMode.loading => AppColors.orange900,
      _ListStateMode.empty => AppColors.grey700,
      _ListStateMode.error => tokens.error,
    };

    return Center(
      child: Padding(
        padding: EdgeInsets.all(tokens.spaceLg),
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(tokens.spaceLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_mode == _ListStateMode.loading)
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: color,
                    ),
                  )
                else
                  Icon(icon, color: color, size: 36),
                SizedBox(height: tokens.spaceMd),
                Text(
                  message,
                  key: messageKey,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: _mode == _ListStateMode.error
                        ? tokens.error
                        : AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  SizedBox(height: tokens.spaceMd),
                  SizedBox(
                    width: 200,
                    child: FilledButton(
                      onPressed: onAction,
                      child: Text(actionLabel!),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ListStateMode { loading, empty, error }
