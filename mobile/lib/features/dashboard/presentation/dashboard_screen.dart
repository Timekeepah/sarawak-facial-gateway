import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_brand_mark.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_bloc.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_event.dart';
import 'package:sfg_mobile/features/dashboard/bloc/dashboard_state.dart';
import 'package:sfg_mobile/features/dashboard/data/dashboard_repository.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  String _formatMyr(double amount) => 'MYR ${amount.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            SfgBrandMark(size: 34),
            SizedBox(width: 10),
            Text('SFG Wallet'),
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
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.errorMessage ?? 'No dashboard data yet.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => context.read<DashboardBloc>().add(
                        const DashboardRefreshRequested(),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              context.read<DashboardBloc>().add(
                const DashboardRefreshRequested(),
              );
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Text(
                  'Hello, ${snapshot.greetingName}.',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Synthetic data mode · ready for Supabase stream wiring.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                _WalletCard(
                  wallet: snapshot.wallet,
                  balanceHidden: state.balanceHidden,
                  formatMyr: _formatMyr,
                  onToggleVisibility: () => context.read<DashboardBloc>().add(
                    const DashboardBalanceVisibilityToggled(),
                  ),
                  onSimulateTopUp: () => context.read<DashboardBloc>().add(
                    const DashboardTopUpSimulated(amount: 20),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ActionChip(
                      avatar: const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: AppColors.orange800,
                      ),
                      label: const Text('Nearest Kiosk'),
                      onPressed: () => context.go('/kiosks'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.receipt_long_outlined,
                        size: 18,
                        color: AppColors.orange800,
                      ),
                      label: const Text('Receipts'),
                      onPressed: () => context.go('/receipts'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.notifications_outlined,
                        size: 18,
                        color: AppColors.orange800,
                      ),
                      label: const Text('Notifications'),
                      onPressed: () => context.push('/notifications'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Recent activity',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            TextButton(
                              onPressed: () => context.go('/receipts'),
                              child: const Text('View all'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < snapshot.recentActivity.length; i++)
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
    required this.onSimulateTopUp,
  });

  final WalletSummary wallet;
  final bool balanceHidden;
  final String Function(double) formatMyr;
  final VoidCallback onToggleVisibility;
  final VoidCallback onSimulateTopUp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.orange600,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Available balance',
                    style: TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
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
                ],
              ),
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.white,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            balanceHidden
                ? '${wallet.currency} ••••••'
                : formatMyr(wallet.availableBalance),
            key: const Key('dashboard_balance_text'),
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${wallet.familyMemberCount} family profiles linked (demo)',
            style: TextStyle(
              color: AppColors.white.withValues(alpha: 0.85),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            key: const Key('dashboard_demo_topup_button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.orange900,
            ),
            onPressed: onSimulateTopUp,
            child: const Text('Simulate +MYR 20 top-up'),
          ),
        ],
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
    final prefix = item.isCredit ? '+' : '−';
    final color = item.isCredit ? AppColors.green : AppColors.ink;
    final badgeBg = item.isCredit ? AppColors.greenSoft : AppColors.orange50;
    final badgeFg = item.isCredit ? AppColors.green : AppColors.orange800;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: badgeBg,
            child: Text(
              prefix,
              style: TextStyle(
                color: badgeFg,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.occurredAt.year}-${item.occurredAt.month.toString().padLeft(2, '0')}-${item.occurredAt.day.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: AppColors.grey500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$prefix${formatMyr(item.amount)}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
