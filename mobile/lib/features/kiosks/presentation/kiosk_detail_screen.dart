import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_map_card.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

class KioskDetailScreen extends StatelessWidget {
  const KioskDetailScreen({
    super.key,
    required this.kioskId,
    this.tileProvider,
  });

  final String kioskId;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final state = context.watch<KioskCubit>().state;
    KioskLocation? fromState;
    for (final kiosk in state.kiosks) {
      if (kiosk.id == kioskId) {
        fromState = kiosk;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kiosk map')),
      body: FutureBuilder<KioskLocation?>(
        future: fromState != null
            ? Future.value(fromState)
            : context.read<KioskRepository>().getKioskById(kioskId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final kiosk = snapshot.data;
          if (kiosk == null) {
            return const Center(child: Text('Kiosk not found.'));
          }

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.all(tokens.spaceXl),
                children: [
                  SfgMapCard(
                    latitude: kiosk.latitude,
                    longitude: kiosk.longitude,
                    label: kiosk.name,
                    height: 260,
                    tileProvider: tileProvider,
                  ),
                  SizedBox(height: tokens.spaceLg),
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(tokens.spaceXl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kiosk.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          SizedBox(height: tokens.spaceXs),
                          Text(
                            kiosk.merchantName.isNotEmpty
                                ? '${kiosk.merchantName} · ${kiosk.area}'
                                : kiosk.area,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          SizedBox(height: tokens.spaceMd),
                          Wrap(
                            spacing: tokens.spaceSm,
                            runSpacing: tokens.spaceSm,
                            children: [
                              Chip(
                                label: Text(
                                  kiosk.isActive ? 'Active' : 'Offline',
                                ),
                                backgroundColor: kiosk.isActive
                                    ? tokens.successContainer
                                    : AppColors.grey100,
                                side: BorderSide.none,
                              ),
                              if (kiosk.distanceKm != null)
                                Chip(
                                  key: const Key('kiosk_detail_distance'),
                                  label: Text(
                                    '${kiosk.distanceKm!.toStringAsFixed(1)} km away',
                                  ),
                                ),
                            ],
                          ),
                        ],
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
