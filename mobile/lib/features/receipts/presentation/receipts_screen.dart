import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

/// Screens 10 (Receipts) and 11 (Receipts empty).
class ReceiptsScreen extends StatelessWidget {
  const ReceiptsScreen({super.key});

  static const List<(String value, String label)> _filters = [
    ('all', 'All'),
    ('purchase', 'Payments'),
    ('topup', 'Top-ups'),
  ];

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 132,
      title: 'Receipts',
      trailing: IconButton(
        tooltip: 'Sync receipts',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () => context.read<ReceiptsCubit>().syncReceipts(),
        icon: const Icon(Icons.sync, color: AppColors.paper),
      ),
      body: BlocBuilder<ReceiptsCubit, ReceiptsState>(
        builder: (context, state) {
          if (state.isLoading && state.receipts.isEmpty) {
            return const SfgListStateView.loading(
              message: 'Loading receipts...',
            );
          }
          if (state.errorMessage != null && state.receipts.isEmpty) {
            return SfgListStateView.error(
              message: state.errorMessage!,
              onAction: () => context.read<ReceiptsCubit>().loadReceipts(),
            );
          }

          final visible = state.filteredReceipts;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.isOffline) ...[
                const SfgStatusBanner(
                  key: Key('receipts_offline_banner'),
                  tone: SfgStatusTone.offline,
                  message: ReceiptLoadResult.offlineBannerMessage,
                ),
                const SizedBox(height: 16),
              ],
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _filters.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      _FilterChip(
                        label: _filters[i].$2,
                        selected: state.selectedType == _filters[i].$1,
                        onTap: () => context.read<ReceiptsCubit>().setFilter(
                          _filters[i].$1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (visible.isEmpty)
                SfgListStateView.empty(
                  artName: 'empty-door-closed',
                  message: 'No receipts yet',
                  subtitle:
                      'Your first kiosk payment or top-up will show up here.',
                  messageKey: const Key('receipts_empty_text'),
                  actionLabel: 'Find a kiosk',
                  onAction: () => context.go('/kiosks'),
                )
              else
                for (var i = 0; i < visible.length; i++) ...[
                  _ReceiptRow(
                    receipt: visible[i],
                    onTap: () => context.go('/receipts/${visible[i].id}'),
                  ),
                  if (i < visible.length - 1)
                    const Divider(color: AppColors.grey200),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.lintel : AppColors.grey500,
          width: 1.5,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({required this.receipt, required this.onTap});

  final ReceiptRecord receipt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isTopUp = receipt.type == 'topup';
    final normalizedStatus = receipt.status.trim().toLowerCase();
    final isCompleted = normalizedStatus == 'completed';
    final isFailed =
        normalizedStatus == 'failed' ||
        normalizedStatus == 'rejected' ||
        normalizedStatus == 'cancelled' ||
        normalizedStatus == 'reversed';
    final isCompletedCredit = receipt.isCredit && isCompleted;
    final placeText = (receipt.merchantLocation?.trim().isNotEmpty ?? false)
        ? receipt.merchantLocation!.trim()
        : 'Location not recorded';
    final iconName = isCompleted
        ? (receipt.isCredit ? 'arrow-in' : 'arrow-out')
        : (isFailed ? 'alert' : 'info');
    final iconColor = isFailed ? AppColors.red : AppColors.lintel;
    final iconBg = isFailed ? AppColors.redSoft : AppColors.tint;
    final amountColor = isCompletedCredit
        ? AppColors.green
        : (isFailed
              ? AppColors.red
              : (!isCompleted ? AppColors.slate : AppColors.ink));
    final statusWord = isFailed ? 'Failed' : 'Pending';

    return InkWell(
      key: Key('receipt_item_${receipt.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(shape: BoxShape.circle, color: iconBg),
              alignment: Alignment.center,
              child: SfgIcon(iconName, size: 20, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    receipt.merchantName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (!isTopUp)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SfgIcon(
                          'map-pin',
                          size: 14,
                          color: AppColors.slate,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            isCompleted
                                ? placeText
                                : '$placeText · $statusWord',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              color: isFailed ? AppColors.red : AppColors.slate,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      isCompleted
                          ? receipt.reference
                          : '${receipt.reference} · $statusWord',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: isFailed ? AppColors.red : AppColors.slate,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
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
    );
  }
}
