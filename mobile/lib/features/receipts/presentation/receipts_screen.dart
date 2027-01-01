import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/feature_placeholder_view.dart';
import 'package:sfg_mobile/features/receipts/bloc/receipts_cubit.dart';

class ReceiptsScreen extends StatelessWidget {
  const ReceiptsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null && state.receipts.isEmpty) {
            return Center(child: Text(state.errorMessage!));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const FeaturePlaceholderBanner(
                eyebrow: 'Offline cache placeholder',
                description: 'Receipts are currently in memory. SQLite caching and Supabase sync plug in behind ReceiptRepository next.',
                icon: Icons.offline_pin_outlined,
              ),
              const SizedBox(height: 18),
              for (final receipt in state.receipts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      key: Key('receipt_item_${receipt.id}'),
                      onTap: () => context.go('/receipts/${receipt.id}'),
                      leading: CircleAvatar(
                        backgroundColor: receipt.isCachedOffline
                            ? AppColors.greenSoft
                            : AppColors.grey100,
                        child: Icon(
                          receipt.isCachedOffline
                              ? Icons.offline_pin_outlined
                              : Icons.cloud_outlined,
                          color: receipt.isCachedOffline
                              ? AppColors.green
                              : AppColors.grey500,
                        ),
                      ),
                      title: Text(
                        receipt.merchantName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${receipt.reference} · ${receipt.isCachedOffline ? 'Cached offline' : 'Online only'}',
                      ),
                      trailing: Text(
                        'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
