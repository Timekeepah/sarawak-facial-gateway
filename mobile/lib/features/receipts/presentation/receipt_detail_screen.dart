import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class ReceiptDetailScreen extends StatelessWidget {
  const ReceiptDetailScreen({super.key, required this.receiptId});

  final String receiptId;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<ReceiptRepository>();

    return Scaffold(
      appBar: AppBar(title: const Text('Receipt detail')),
      body: FutureBuilder<ReceiptRecord?>(
        future: repo.getReceiptById(receiptId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final receipt = snapshot.data;
          if (receipt == null) {
            return const Center(child: Text('Receipt not found.'));
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TRANSACTION RECEIPT',
                        style: TextStyle(
                          color: AppColors.orange800,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        receipt.merchantName,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      _DetailRow(label: 'Reference', value: receipt.reference),
                      const Divider(),
                      _DetailRow(label: 'Status', value: receipt.status),
                      const Divider(),
                      _DetailRow(
                        label: 'Offline cache',
                        value: receipt.isCachedOffline ? 'Saved' : 'Not cached',
                      ),
                      const Divider(),
                      _DetailRow(
                        label: 'Issued',
                        value: receipt.issuedAt.toIso8601String(),
                      ),
                    ],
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.grey500)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
