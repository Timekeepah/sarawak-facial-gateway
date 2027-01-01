import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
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
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null && state.receipts.isEmpty) {
            return Center(child: Text(state.errorMessage!));
          }

          final visible = state.filteredReceipts;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceXl,
                  tokens.spaceSm,
                  tokens.spaceXl,
                  tokens.spaceXxl,
                ),
                children: [
                  if (state.isOffline) ...[
                    Container(
                      key: const Key('receipts_offline_banner'),
                      padding: EdgeInsets.all(tokens.spaceMd),
                      decoration: BoxDecoration(
                        color: tokens.offlineBanner,
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.cloud_off_outlined,
                            color: tokens.offlineBannerForeground,
                          ),
                          SizedBox(width: tokens.spaceSm),
                          Expanded(
                            child: Text(
                              ReceiptLoadResult.offlineBannerMessage,
                              style: TextStyle(
                                color: tokens.offlineBannerForeground,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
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
                  SizedBox(height: tokens.spaceLg),
                  if (visible.isEmpty)
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceXxl),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.receipt_long_outlined,
                              color: AppColors.grey500,
                              size: 40,
                            ),
                            SizedBox(height: tokens.spaceSm),
                            Text(
                              'No receipts yet.',
                              key: const Key('receipts_empty_text'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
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
                                  : AppColors.grey100,
                              child: Icon(
                                receipt.isCachedOffline
                                    ? Icons.offline_pin_outlined
                                    : Icons.cloud_outlined,
                                color: receipt.isCachedOffline
                                    ? tokens.success
                                    : AppColors.grey500,
                              ),
                            ),
                            title: Text(
                              receipt.merchantName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${receipt.reference} · ${receipt.isCachedOffline ? 'Cached offline' : 'Online only'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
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
