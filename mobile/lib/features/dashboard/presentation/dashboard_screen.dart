import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/utils/sfg_date_format.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_state.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/dashboard/presentation/widgets/animated_activity_tile.dart';
import 'package:sfg_mobile/features/dashboard/presentation/widgets/rolling_balance_text.dart';
import 'package:sfg_mobile/features/notifications/data/notification_permission_service.dart';

/// Screen 8 (Home) and Screen 15 (Top-up bottom sheet).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _permissionCheckScheduled = false;
  bool _hasSeededActivity = false;
  final Set<String> _knownActivityIds = <String>{};
  final Set<String> _freshActivityIds = <String>{};

  @override
  void initState() {
    super.initState();
    final initial = context.read<DashboardBloc>().state.snapshot;
    if (initial != null) {
      _hasSeededActivity = true;
      _knownActivityIds.addAll(initial.recentActivity.map((e) => e.id));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_permissionCheckScheduled) {
      return;
    }
    _permissionCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_maybePromptNotificationPermission());
    });
  }

  Future<void> _maybePromptNotificationPermission() async {
    if (!mounted) {
      return;
    }
    NotificationPermissionService service;
    try {
      service = context.read<NotificationPermissionService>();
    } catch (_) {
      return;
    }

    if (await service.hasPrompted()) {
      return;
    }
    final status = await service.checkStatus();
    if (status == NotificationPermissionStatus.granted) {
      return;
    }
    await service.markPrompted();
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierColor: const Color(0x99171717),
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text('Allow notifications'),
          content: const Text(
            'SFG Mobile can alert you when a kiosk payment or wallet top-up '
            'completes. You can keep using the app and check your alerts here '
            'even if you say no.',
          ),
          actions: [
            TextButton(
              key: const Key('notif_perm_decline_button'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Not now'),
            ),
            FilledButton(
              key: const Key('notif_perm_allow_button'),
              style: FilledButton.styleFrom(minimumSize: const Size(112, 52)),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                unawaited(service.requestPermission());
              },
              child: const Text('Allow'),
            ),
          ],
        );
      },
    );
  }

  String _formatMyr(double amount) => 'MYR ${amount.toStringAsFixed(2)}';

  Future<void> _openTopUpSheet(BuildContext context) async {
    final amount = await showModalBottomSheet<double>(
      context: context,
      barrierColor: const Color(0x99171717),
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _TopUpSheet(),
    );
    if (amount != null && context.mounted) {
      context.read<DashboardBloc>().add(
        DashboardTopUpSimulated(amount: amount),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return BlocConsumer<DashboardBloc, DashboardState>(
      listener: (context, state) {
        final snapshot = state.snapshot;
        if (snapshot == null) {
          _hasSeededActivity = false;
          _knownActivityIds.clear();
          _freshActivityIds.clear();
          return;
        }
        final incomingIds = snapshot.recentActivity.map((e) => e.id).toSet();
        if (!_hasSeededActivity) {
          _hasSeededActivity = true;
          _knownActivityIds
            ..clear()
            ..addAll(incomingIds);
          return;
        }
        for (final item in snapshot.recentActivity) {
          if (item.isCompleted && !_knownActivityIds.contains(item.id)) {
            _freshActivityIds.add(item.id);
            _knownActivityIds.add(item.id);
          }
        }
      },
      builder: (context, state) {
        final snapshot = state.snapshot;
        final greeting = snapshot == null
            ? 'Hello.'
            : 'Hello, ${snapshot.greetingName}.';

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
          ),
          child: Scaffold(
            backgroundColor: AppColors.paper,
            body: Column(
              children: [
                // Flat #EA580C header 300 dp with faint receding arches.
                // Every word on orange is >= 19 dp bold.
                Container(
                  constraints: BoxConstraints(minHeight: 272 + topInset),
                  width: double.infinity,
                  color: AppColors.door,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ExcludeSemantics(
                          child: ClipRect(
                            child: CustomPaint(
                              painter: SfgHeaderArchesPainter(),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(20, topInset + 12, 12, 20),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        greeting,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          color: AppColors.paper,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          height: 28 / 22,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      key: const Key(
                                        'dashboard_notifications_button',
                                      ),
                                      tooltip: 'Notifications',
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      onPressed: () =>
                                          context.push('/notifications'),
                                      icon: const SfgIcon(
                                        'bell',
                                        size: 24,
                                        color: AppColors.paper,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  children: [
                                    const Text(
                                      'Wallet balance',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: AppColors.paper,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        height: 24 / 19,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (snapshot != null)
                                      IconButton(
                                        tooltip: state.balanceHidden
                                            ? 'Show balance'
                                            : 'Hide balance',
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        onPressed: () =>
                                            context.read<DashboardBloc>().add(
                                              const DashboardBalanceVisibilityToggled(),
                                            ),
                                        icon: SfgIcon(
                                          state.balanceHidden
                                              ? 'eye'
                                              : 'eye-off',
                                          size: 22,
                                          color: AppColors.paper,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: RollingBalanceText(
                                    amount: snapshot?.wallet.availableBalance,
                                    currency:
                                        snapshot?.wallet.currency ?? 'MYR',
                                    hidden: state.balanceHidden,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      color: AppColors.paper,
                                      fontSize: 48,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.9,
                                      height: 56 / 48,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SizedBox(
                                  width: 160,
                                  height: 52,
                                  child: FilledButton(
                                    key: const Key('dashboard_topup_button'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.paper,
                                      foregroundColor: AppColors.lintel,
                                      minimumSize: const Size(160, 52),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      textStyle: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: snapshot == null
                                        ? null
                                        : () => _openTopUpSheet(context),
                                    child: const Text('Top up'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // White content sheet (28 dp top corners) seamlessly meeting #EA580C header.
                Expanded(
                  child: ColoredBox(
                    color: AppColors.door,
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildSheetBody(context, state),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetBody(BuildContext context, DashboardState state) {
    final snapshot = state.snapshot;
    if (state.status == DashboardStatus.loading && snapshot == null) {
      return const SfgListStateView.loading(message: 'Loading wallet...');
    }
    if (snapshot == null) {
      return SfgListStateView.error(
        message: state.errorMessage ?? 'No dashboard data yet.',
        onAction: () => context.read<DashboardBloc>().add(
          const DashboardRefreshRequested(),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.door,
      onRefresh: () async {
        context.read<DashboardBloc>().add(const DashboardRefreshRequested());
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.errorMessage != null &&
                      state.errorMessage!.isNotEmpty) ...[
                    SfgStatusBanner(
                      key: const Key('dashboard_error_banner'),
                      tone: SfgStatusTone.error,
                      message: state.errorMessage!,
                    ),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent activity',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 26 / 20,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/receipts'),
                        child: const Text('View all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (snapshot.recentActivity.isEmpty)
                    const SfgStatusBanner(
                      tone: SfgStatusTone.info,
                      svgIcon: 'tab-receipts',
                      message: 'No recent activity yet.',
                    )
                  else
                    for (
                      var i = 0;
                      i < snapshot.recentActivity.length;
                      i++
                    ) ...[
                      AnimatedActivityTile(
                        key: ValueKey(
                          'activity_${snapshot.recentActivity[i].id}',
                        ),
                        animateIn: _freshActivityIds.contains(
                          snapshot.recentActivity[i].id,
                        ),
                        onAnimationComplete: () {
                          _freshActivityIds.remove(
                            snapshot.recentActivity[i].id,
                          );
                        },
                        child: _ActivityTile(
                          item: snapshot.recentActivity[i],
                          formatMyr: _formatMyr,
                          onTap: () => context.go('/receipts'),
                        ),
                      ),
                      if (i < snapshot.recentActivity.length - 1)
                        const Divider(color: AppColors.grey200),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopUpSheet extends StatefulWidget {
  const _TopUpSheet();

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  static const List<int> _presets = [20, 50, 100, 200, 500];
  final TextEditingController _customController = TextEditingController();
  double _selectedAmount = 20;
  String? _error;

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  double? get _activeAmount {
    final customText = _customController.text.trim();
    return customText.isEmpty ? _selectedAmount : double.tryParse(customText);
  }

  void _confirm() {
    final customText = _customController.text.trim();
    final amount = _activeAmount;
    if (amount == null || amount < 1 || amount > 5000) {
      setState(() => _error = 'Enter an amount from MYR 1.00 to MYR 5,000.00.');
      return;
    }
    if (customText.isNotEmpty &&
        !RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(customText)) {
      setState(() => _error = 'Use no more than two decimal places.');
      return;
    }
    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final displayAmount = _activeAmount;
    final buttonLabel = displayAmount != null && displayAmount >= 1
        ? 'Top up MYR ${displayAmount.toStringAsFixed(2)}'
        : 'Top up';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Top up wallet',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const SfgIcon('close', size: 22, color: AppColors.ink),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Top-up is simulated in this prototype. No bank or card is used.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                height: 20 / 14,
                color: AppColors.slate,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in _presets)
                  _AmountPresetButton(
                    key: Key('topup_preset_$preset'),
                    label: 'MYR $preset',
                    selected:
                        _customController.text.trim().isEmpty &&
                        _selectedAmount == preset.toDouble(),
                    onTap: () {
                      setState(() {
                        _selectedAmount = preset.toDouble();
                        _customController.clear();
                        _error = null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SfgLabeledField(
              label: 'Other amount, MYR 1 to 5,000',
              fieldKey: const Key('topup_custom_field'),
              controller: _customController,
              hintText: '20.00',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              SfgStatusBanner(tone: SfgStatusTone.error, message: _error!),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('topup_confirm_button'),
              onPressed: _confirm,
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountPresetButton extends StatelessWidget {
  const _AmountPresetButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.lintel : AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.lintel : AppColors.grey500,
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.paper : AppColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.item,
    required this.formatMyr,
    required this.onTap,
  });

  final DashboardActivityItem item;
  final String Function(double) formatMyr;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = item.status.trim().toLowerCase();
    final isCompleted = item.isCompleted;
    final isFailed =
        normalizedStatus == 'failed' ||
        normalizedStatus == 'rejected' ||
        normalizedStatus == 'cancelled' ||
        normalizedStatus == 'reversed';
    final isCompletedCredit = item.isCredit && isCompleted;
    final prefix = isCompletedCredit ? '+' : (isCompleted ? '−' : '');
    final amountColor = isCompletedCredit
        ? AppColors.green
        : (isFailed
              ? AppColors.red
              : (!isCompleted ? AppColors.slate : AppColors.ink));
    final dateText = formatSfgDate(item.occurredAt);
    final subtitleText = isCompleted
        ? dateText
        : (isFailed ? '$dateText · Failed' : '$dateText · Pending');
    final iconName = isCompleted
        ? (item.isCredit ? 'arrow-in' : 'arrow-out')
        : (isFailed ? 'alert' : 'info');
    final iconColor = isFailed ? AppColors.red : AppColors.lintel;
    final iconBg = isFailed ? AppColors.redSoft : AppColors.tint;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconBg,
                ),
                alignment: Alignment.center,
                child: SfgIcon(iconName, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isFailed ? AppColors.red : AppColors.slate,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$prefix${formatMyr(item.amount)}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: amountColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
