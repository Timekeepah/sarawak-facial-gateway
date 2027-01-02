import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

/// Screen 9 (Kiosks): flat `#EA580C` header 132, search field, live in-app map
/// with OpenStreetMap credit, nearest list, location-off hint, and
/// `kiosk-terminal.svg` empty state.
class KiosksScreen extends StatelessWidget {
  const KiosksScreen({super.key, this.tileProvider});

  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 132,
      title: 'Kiosks',
      trailing: IconButton(
        tooltip: 'Refresh kiosks',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () => context.read<KioskCubit>().loadKiosks(),
        icon: const SfgIcon('locate', size: 24, color: AppColors.paper),
      ),
      body: BlocBuilder<KioskCubit, KioskState>(
        builder: (context, state) {
          if (state.isLoading && state.kiosks.isEmpty) {
            return const SfgListStateView.loading(message: 'Loading kiosks...');
          }
          if (state.errorMessage != null && state.kiosks.isEmpty) {
            return SfgListStateView.error(
              message: state.errorMessage!,
              onAction: () => context.read<KioskCubit>().loadKiosks(),
            );
          }

          final visible = state.filteredKiosks;
          final nearest = state.nearest;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 52,
                child: TextField(
                  key: const Key('kiosks_search_field'),
                  decoration: const InputDecoration(
                    hintText: 'Search kiosks by name',
                    prefixIcon: Padding(
                      padding: EdgeInsets.all(14),
                      child: SfgIcon(
                        'search',
                        size: 20,
                        color: AppColors.slate,
                      ),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  onChanged: (value) =>
                      context.read<KioskCubit>().updateSearch(value),
                ),
              ),
              const SizedBox(height: 16),
              if (state.kiosks.isNotEmpty) ...[
                _KiosksOverviewMap(
                  kiosks: visible.isNotEmpty ? visible : state.kiosks,
                  userLatitude: state.userLatitude,
                  userLongitude: state.userLongitude,
                  tileProvider: tileProvider,
                ),
                const SizedBox(height: 16),
              ],
              if (state.locationHint != null) ...[
                SfgStatusBanner(
                  key: const Key('kiosks_location_hint'),
                  tone: SfgStatusTone.warning,
                  svgIcon: 'map-pin',
                  message: state.locationHint!,
                  trailing: TextButton(
                    onPressed: () =>
                        context.read<KioskCubit>().openLocationSettings(),
                    child: const Text('Settings'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (state.kiosks.isEmpty)
                const SfgListStateView.empty(
                  artName: 'kiosk-terminal',
                  message: 'No kiosks have coordinates yet',
                  messageKey: Key('kiosks_empty_text'),
                )
              else if (visible.isEmpty)
                const SfgListStateView.empty(
                  icon: Icons.search_off_outlined,
                  message: 'No kiosks match your search.',
                )
              else ...[
                Text(
                  state.locationAvailable ? 'Nearest first' : 'All kiosks',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate,
                  ),
                ),
                const SizedBox(height: 10),
                for (final kiosk in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _KioskRowCard(
                      kioskId: kiosk.id,
                      name: kiosk.name,
                      area: kiosk.area,
                      distanceKm: kiosk.distanceKm,
                      isActive: kiosk.isActive,
                      isSelected:
                          nearest?.id == kiosk.id &&
                          state.searchQuery.trim().isEmpty,
                      onTap: () => context.go('/kiosks/${kiosk.id}'),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _KiosksOverviewMap extends StatelessWidget {
  const _KiosksOverviewMap({
    required this.kiosks,
    this.userLatitude,
    this.userLongitude,
    this.tileProvider,
  });

  final List<KioskLocation> kiosks;
  final double? userLatitude;
  final double? userLongitude;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final center = (userLatitude != null && userLongitude != null)
        ? LatLng(userLatitude!, userLongitude!)
        : LatLng(kiosks.first.latitude, kiosks.first.longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 150,
        child: Stack(
          children: [
            FlutterMap(
              key: const Key('kiosks_overview_map'),
              options: MapOptions(
                initialCenter: center,
                initialZoom: 13,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'my.sfg.sfg_mobile',
                  tileProvider: tileProvider ?? NetworkTileProvider(),
                ),
                MarkerLayer(
                  markers: [
                    for (final kiosk in kiosks)
                      Marker(
                        point: LatLng(kiosk.latitude, kiosk.longitude),
                        width: 36,
                        height: 36,
                        child: Tooltip(
                          message: kiosk.name,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.door,
                            size: 32,
                          ),
                        ),
                      ),
                    if (userLatitude != null && userLongitude != null)
                      Marker(
                        point: LatLng(userLatitude!, userLongitude!),
                        width: 24,
                        height: 24,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.blue,
                            border: Border.all(
                              color: AppColors.paper,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const Positioned(
              right: 8,
              bottom: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.all(Radius.circular(6)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KioskRowCard extends StatelessWidget {
  const _KioskRowCard({
    required this.kioskId,
    required this.name,
    required this.area,
    required this.distanceKm,
    required this.isActive,
    required this.isSelected,
    required this.onTap,
  });

  final String kioskId;
  final String name;
  final String area;
  final double? distanceKm;
  final bool isActive;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.tintSoft : AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSelected ? AppColors.peach : AppColors.grey200,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        key: Key('kiosk_item_$kioskId'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.tint,
                ),
                alignment: Alignment.center,
                child: const SfgIcon(
                  'tab-kiosks',
                  size: 20,
                  color: AppColors.lintel,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      distanceKm != null
                          ? '$area · ${distanceKm!.toStringAsFixed(1)} km'
                          : area,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppColors.slate,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SfgIcon(
                          isActive ? 'check-circle' : 'info',
                          size: 14,
                          color: isActive ? AppColors.green : AppColors.slate,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isActive ? 'Active' : 'Unavailable',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive ? AppColors.green : AppColors.slate,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SfgIcon('chevron-right', size: 20, color: AppColors.slate),
            ],
          ),
        ),
      ),
    );
  }
}
