import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class ReceiptsScreen extends StatelessWidget {
  const ReceiptsScreen({super.key});

  static const List<(String value, String label)> _filters = [
    ('all', 'All'),
    ('purchase', 'Payments'),
    ('topup', 'Top-ups'),
    ('transfer_out', 'Sent'),
    ('transfer_in', 'Received'),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Receipts'),
        actions: [
          IconButton(
            tooltip: 'Sync receipts',
            icon: const Icon(Icons.sync),
            onPressed: () => context.read<ReceiptsCubit>().syncReceipts(),
          ),
        ],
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
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.all(tokens.spaceMd),
                children: [
                  if (state.isOffline) ...[
                    const SfgStatusBanner(
                      key: Key('receipts_offline_banner'),
                      tone: SfgStatusTone.info,
                      icon: Icons.cloud_off_outlined,
                      message: ReceiptLoadResult.offlineBannerMessage,
                    ),
                    SizedBox(height: tokens.spaceMd),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final filter in _filters) ...[
                          ChoiceChip(
                            label: Text(filter.$2),
                            selected: state.selectedType == filter.$1,
                            onSelected: (_) => context
                                .read<ReceiptsCubit>()
                                .setFilter(filter.$1),
                          ),
                          SizedBox(width: tokens.spaceSm),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: tokens.spaceMd),
                  if (visible.isEmpty)
                    const SfgListStateView.empty(
                      icon: Icons.receipt_long_outlined,
                      message: 'No receipts yet.',
                      messageKey: Key('receipts_empty_text'),
                    )
                  else
                    for (final receipt in visible)
                      Padding(
                        padding: EdgeInsets.only(bottom: tokens.spaceSm),
                        child: Card(
                          child: ListTile(
                            key: Key('receipt_item_${receipt.id}'),
                            onTap: () => context.go('/receipts/${receipt.id}'),
                            leading: CircleAvatar(
                              backgroundColor: receipt.isCachedOffline
                                  ? tokens.successContainer
                                  : tokens.infoContainer,
                              child: Icon(
                                receipt.isCachedOffline
                                    ? Icons.offline_pin_outlined
                                    : Icons.cloud_outlined,
                                color: receipt.isCachedOffline
                                    ? tokens.success
                                    : tokens.info,
                              ),
                            ),
                            title: Text(
                              receipt.merchantName,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${receipt.reference} · ${receipt.isCachedOffline ? 'Cached offline' : 'Online only'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: receipt.isCredit
                                        ? tokens.success
                                        : AppColors.ink,
                                  ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
