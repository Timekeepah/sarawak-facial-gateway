import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_state.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';
import 'package:sfg_mobile/features/notifications/data/notification_permission_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _permissionCheckScheduled = false;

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

    final tokens = context.tokens;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.radiusXl),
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
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            SfgBrandMark(size: 34, inverted: true),
            SizedBox(width: 12),
            Flexible(
              child: Text('SFG Wallet', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('dashboard_notifications_button'),
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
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
            onRefresh: () async {
              context.read<DashboardBloc>().add(
                const DashboardRefreshRequested(),
              );
            },
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
                child: ListView(
                  padding: EdgeInsets.all(tokens.spaceMd),
                  children: [
                    Text(
                      'Hello, ${snapshot.greetingName}.',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    SizedBox(height: tokens.spaceXs),
                    Text(
                      'Your wallet updates live when you top up.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    SizedBox(height: tokens.spaceLg),
                    _WalletCard(
                      wallet: snapshot.wallet,
                      balanceHidden: state.balanceHidden,
                      formatMyr: _formatMyr,
                      onToggleVisibility: () => context
                          .read<DashboardBloc>()
                          .add(const DashboardBalanceVisibilityToggled()),
                      onTopUpPressed: () => _openTopUpSheet(context),
                    ),
                    SizedBox(height: tokens.spaceMd),
                    Wrap(
                      spacing: tokens.spaceSm,
                      runSpacing: tokens.spaceSm,
                      children: [
                        ActionChip(
                          avatar: const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppColors.orange900,
                          ),
                          label: const Text('Nearest Kiosk'),
                          onPressed: () => context.go('/kiosks'),
                        ),
                        ActionChip(
                          avatar: const Icon(
                            Icons.receipt_long_outlined,
                            size: 18,
                            color: AppColors.orange900,
                          ),
                          label: const Text('Receipts'),
                          onPressed: () => context.go('/receipts'),
                        ),
                        ActionChip(
                          avatar: const Icon(
                            Icons.notifications_outlined,
                            size: 18,
                            color: AppColors.orange900,
                          ),
                          label: const Text('Notifications'),
                          onPressed: () => context.push('/notifications'),
                        ),
                      ],
                    ),
                    SizedBox(height: tokens.spaceLg),
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Recent activity',
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.go('/receipts'),
                                  child: const Text('View all'),
                                ),
                              ],
                            ),
                            SizedBox(height: tokens.spaceSm),
                            if (snapshot.recentActivity.isEmpty)
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: tokens.spaceMd,
                                ),
                                child: const SfgStatusBanner(
                                  tone: SfgStatusTone.info,
                                  icon: Icons.receipt_long_outlined,
                                  message: 'No recent activity yet.',
                                ),
                              )
                            else
                              for (
                                var i = 0;
                                i < snapshot.recentActivity.length;
                                i++
                              )
                                Column(
                                  children: [
                                    _ActivityTile(
                                      item: snapshot.recentActivity[i],
                                      formatMyr: _formatMyr,
                                    ),
                                    if (i < snapshot.recentActivity.length - 1)
                                      const Divider(),
                                  ],
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.balanceHidden,
    required this.formatMyr,
    required this.onToggleVisibility,
    required this.onTopUpPressed,
  });

  final WalletSummary wallet;
  final bool balanceHidden;
  final String Function(double) formatMyr;
  final VoidCallback onToggleVisibility;
  final VoidCallback onTopUpPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: EdgeInsets.all(tokens.spaceLg),
      decoration: BoxDecoration(
        color: AppColors.orange900,
        borderRadius: BorderRadius.circular(tokens.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: Text(
                  'Available balance',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: onToggleVisibility,
                child: Text(
                  balanceHidden ? 'Show' : 'Hide',
                  style: const TextStyle(
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.white,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.white,
              ),
            ],
          ),
          SizedBox(height: tokens.spaceSm),
          Text(
            balanceHidden
                ? '${wallet.currency} ••••••'
                : formatMyr(wallet.availableBalance),
            key: const Key('dashboard_balance_text'),
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: AppColors.white, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: tokens.spaceXs),
          const Text(
            'Top-ups are simulated for this prototype.',
            style: TextStyle(color: AppColors.orange50, fontSize: 14),
          ),
          SizedBox(height: tokens.spaceLg),
          FilledButton(
            key: const Key('dashboard_topup_button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.orange900,
            ),
            onPressed: onTopUpPressed,
            child: const Text('Top up wallet'),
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
  static const List<int> _presets = [10, 20, 50, 100, 200];
  final TextEditingController _customController = TextEditingController();
  double _selectedAmount = 10;
  String? _error;

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _confirm() {
    final customText = _customController.text.trim();
    final amount = customText.isEmpty
        ? _selectedAmount
        : double.tryParse(customText);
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
    final tokens = context.tokens;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spaceLg,
        0,
        tokens.spaceLg,
        MediaQuery.viewInsetsOf(context).bottom + tokens.spaceLg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Top up wallet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: tokens.spaceXs),
            Text(
              'Simulated top-up (no bank or card connected).',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            SizedBox(height: tokens.spaceMd),
            Wrap(
              spacing: tokens.spaceSm,
              runSpacing: tokens.spaceSm,
              children: [
                for (final preset in _presets)
                  ChoiceChip(
                    key: Key('topup_preset_$preset'),
                    label: Text('MYR $preset'),
                    selected:
                        _customController.text.trim().isEmpty &&
                        _selectedAmount == preset.toDouble(),
                    onSelected: (_) {
                      setState(() {
                        _selectedAmount = preset.toDouble();
                        _customController.clear();
                        _error = null;
                      });
                    },
                  ),
              ],
            ),
            SizedBox(height: tokens.spaceMd),
            SfgLabeledField(
              label: 'Or enter custom amount (MYR)',
              fieldKey: const Key('topup_custom_field'),
              controller: _customController,
              hintText: '10.00',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              SizedBox(height: tokens.spaceSm),
              SfgStatusBanner(tone: SfgStatusTone.error, message: _error!),
            ],
            SizedBox(height: tokens.spaceLg),
            FilledButton(
              key: const Key('topup_confirm_button'),
              onPressed: _confirm,
              child: const Text('Confirm top up'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item, required this.formatMyr});

  final DashboardActivityItem item;
  final String Function(double) formatMyr;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final prefix = item.isCredit ? '+' : '−';
    final color = item.isCredit ? tokens.success : AppColors.ink;
    final badgeBg = item.isCredit
        ? tokens.successContainer
        : tokens.warningContainer;
    final badgeFg = item.isCredit ? tokens.success : tokens.warning;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.spaceSm),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: badgeBg,
            child: Icon(
              item.isCredit
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              color: badgeFg,
              size: 18,
            ),
          ),
          SizedBox(width: tokens.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${item.occurredAt.year}-${item.occurredAt.month.toString().padLeft(2, '0')}-${item.occurredAt.day.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SizedBox(width: tokens.spaceSm),
          Text(
            '$prefix${formatMyr(item.amount)}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
