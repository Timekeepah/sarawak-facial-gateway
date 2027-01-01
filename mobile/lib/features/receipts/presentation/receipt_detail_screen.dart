import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_map_card.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';

class ReceiptDetailScreen extends StatelessWidget {
  const ReceiptDetailScreen({
    super.key,
    required this.receiptId,
    this.tileProvider,
  });

  final String receiptId;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<ReceiptRepository>();
    final tokens = context.tokens;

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

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.all(tokens.spaceXl),
                children: [
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(tokens.spaceXl),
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
                          SizedBox(height: tokens.spaceSm),
                          Text(
                            receipt.merchantName,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          SizedBox(height: tokens.spaceMd),
                          Text(
                            'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: receipt.isCredit
                                  ? tokens.success
                                  : AppColors.ink,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: tokens.spaceLg),
                          const Divider(),
                          _DetailRow(
                            label: 'Reference',
                            value: receipt.reference,
                          ),
                          const Divider(),
                          _DetailRow(label: 'Type', value: receipt.type),
                          const Divider(),
                          _DetailRow(label: 'Status', value: receipt.status),
                          if (receipt.merchantLocation != null &&
                              receipt.merchantLocation!.isNotEmpty) ...[
                            const Divider(),
                            _DetailRow(
                              label: 'Location',
                              value: receipt.merchantLocation!,
                            ),
                          ],
                          const Divider(),
                          _DetailRow(
                            label: 'Offline cache',
                            value: receipt.isCachedOffline
                                ? 'Saved'
                                : 'Not cached',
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
                  if (receipt.hasCoordinates) ...[
                    SizedBox(height: tokens.spaceLg),
                    Text(
                      'Where this payment was made',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(height: tokens.spaceSm),
                    SfgMapCard(
                      latitude: receipt.latitude!,
                      longitude: receipt.longitude!,
                      label: receipt.merchantName,
                      tileProvider: tileProvider,
                    ),
                  ],
                ],
              ),
            ),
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
          const SizedBox(width: 12),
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
