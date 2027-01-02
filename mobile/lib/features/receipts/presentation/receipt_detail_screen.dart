import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/utils/sfg_date_format.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_map_card.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/receipts/data/receipt_repository.dart';
import 'package:sfg_mobile/features/receipts/presentation/widgets/receipt_print_reveal.dart';

/// Screen 14 (Receipt detail): single-pin map from the receipt's own coordinates,
/// or "Location not recorded" when missing.
class ReceiptDetailScreen extends StatefulWidget {
  const ReceiptDetailScreen({
    super.key,
    required this.receiptId,
    this.tileProvider,
  });

  final String receiptId;
  final TileProvider? tileProvider;

  @override
  State<ReceiptDetailScreen> createState() => _ReceiptDetailScreenState();
}

class _ReceiptDetailScreenState extends State<ReceiptDetailScreen> {
  late Future<ReceiptRecord?> _receiptFuture;

  @override
  void initState() {
    super.initState();
    _receiptFuture = context.read<ReceiptRepository>().getReceiptById(
      widget.receiptId,
    );
  }

  @override
  void didUpdateWidget(covariant ReceiptDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.receiptId != widget.receiptId) {
      _receiptFuture = context.read<ReceiptRepository>().getReceiptById(
        widget.receiptId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 132,
      title: 'Receipt',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/receipts');
        }
      },
      body: FutureBuilder<ReceiptRecord?>(
        future: _receiptFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.door),
              ),
            );
          }
          final receipt = snapshot.data;
          if (receipt == null) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text('Receipt not found.')),
            );
          }

          final normalizedStatus = receipt.status.trim().toLowerCase();
          final isCompleted = normalizedStatus == 'completed';
          final isFailed =
              normalizedStatus == 'failed' ||
              normalizedStatus == 'rejected' ||
              normalizedStatus == 'cancelled' ||
              normalizedStatus == 'reversed';
          final statusColor = isCompleted
              ? AppColors.green
              : (isFailed ? AppColors.red : AppColors.lintel);
          final statusBg = isCompleted
              ? AppColors.greenSoft
              : (isFailed ? AppColors.redSoft : AppColors.tintSoft);
          final statusIcon = isCompleted
              ? 'check-circle'
              : (isFailed ? 'alert' : 'info');
          final statusLabel = isCompleted
              ? 'Completed'
              : (isFailed ? 'Failed' : 'Pending');
          final mapCaption = isCompleted
              ? 'Paid here. The pin stays where the payment was made, even if the kiosk moves later.'
              : (isFailed
                    ? 'Attempted at this kiosk. Payment was not completed.'
                    : 'Recorded at this kiosk. Payment has not completed yet.');

          return ReceiptPrintReveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'MYR ${receipt.amountMyr.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                    color: (receipt.isCredit && isCompleted)
                        ? AppColors.green
                        : AppColors.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  receipt.merchantName,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SfgIcon(statusIcon, size: 16, color: statusColor),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (receipt.hasCoordinates) ...[
                  SfgMapCard(
                    latitude: receipt.latitude!,
                    longitude: receipt.longitude!,
                    label: receipt.merchantName,
                    tileProvider: widget.tileProvider,
                    height: 180,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    mapCaption,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      height: 18 / 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.slate,
                    ),
                  ),
                ] else if (receipt.type != 'topup') ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.tintSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.peach),
                    ),
                    child: const Row(
                      children: [
                        SfgIcon('map-pin', size: 18, color: AppColors.lintel),
                        SizedBox(width: 8),
                        Text(
                          'Location not recorded',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        _DetailRow(
                          label: 'Date',
                          value: formatSfgDateTime(receipt.issuedAt),
                        ),
                        const Divider(),
                        _DetailRow(
                          label: 'Method',
                          value: _formatMethod(receipt),
                        ),
                        if (receipt.kioskId != null &&
                            receipt.kioskId!.isNotEmpty) ...[
                          const Divider(),
                          _DetailRow(label: 'Kiosk', value: receipt.kioskId!),
                        ],
                        const Divider(),
                        _DetailRow(
                          label: 'Reference',
                          value: receipt.reference,
                        ),
                        const Divider(),
                        _DetailRow(
                          label: 'Balance after',
                          value:
                              'MYR ${receipt.balanceAfter.toStringAsFixed(2)}',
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

  static String _formatMethod(ReceiptRecord receipt) {
    final raw = receipt.authMethod?.trim();
    if (raw == null || raw.isEmpty) {
      return 'Not recorded';
    }
    return switch (raw.toLowerCase()) {
      'guardian_pin' => 'Guardian PIN',
      'face_and_pin' || 'face_pin' => 'Face + PIN',
      'face_only' => 'Face',
      'app_topup' ||
      'topup' ||
      'top_up' ||
      'wallet_topup' ||
      'simulated_topup' => 'Top-up',
      'family_transfer' || 'transfer' => 'Transfer',
      _ => _humanizeMethod(raw),
    };
  }

  static String _humanizeMethod(String raw) {
    final words = raw
        .split(RegExp(r'[_-]+'))
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .toList(growable: false);
    return words.isEmpty ? 'Not recorded' : words.join(' ');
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
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: AppColors.slate,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
