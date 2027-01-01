import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';

class KiosksScreen extends StatelessWidget {
  const KiosksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearest kiosk'),
        actions: [
          IconButton(
            tooltip: 'Refresh kiosks',
            icon: const Icon(Icons.my_location_outlined),
            onPressed: () => context.read<KioskCubit>().loadKiosks(),
          ),
        ],
      ),
      body: BlocBuilder<KioskCubit, KioskState>(
        builder: (context, state) {
          if (state.isLoading && state.kiosks.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null && state.kiosks.isEmpty) {
            return Center(child: Text(state.errorMessage!));
          }

          final visible = state.filteredKiosks;
          final nearest = state.nearest;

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
                  TextField(
                    key: const Key('kiosks_search_field'),
                    onChanged: (value) =>
                        context.read<KioskCubit>().updateSearch(value),
                    decoration: const InputDecoration(
                      labelText: 'Search kiosks by name',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  SizedBox(height: tokens.spaceMd),
                  if (state.locationHint != null) ...[
                    Container(
                      key: const Key('kiosks_location_hint'),
                      padding: EdgeInsets.all(tokens.spaceMd),
                      decoration: BoxDecoration(
                        color: tokens.warningContainer,
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                        border: Border.all(color: AppColors.orange100),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_off_outlined,
                            color: AppColors.orange800,
                          ),
                          SizedBox(width: tokens.spaceSm),
                          Expanded(
                            child: Text(
                              state.locationHint!,
                              style: const TextStyle(
                                color: AppColors.orange900,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context
                                .read<KioskCubit>()
                                .openLocationSettings(),
                            child: const Text('Settings'),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: tokens.spaceMd),
                  ],
                  if (nearest != null && state.searchQuery.trim().isEmpty) ...[
                    Card(
                      color: AppColors.orange50,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(tokens.radiusLg),
                        onTap: () => context.go('/kiosks/${nearest.id}'),
                        child: Padding(
                          padding: EdgeInsets.all(tokens.spaceXl),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'NEAREST ACTIVE KIOSK',
                                style: TextStyle(
                                  color: AppColors.orange800,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                              ),
                              SizedBox(height: tokens.spaceXs),
                              Text(
                                nearest.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              SizedBox(height: tokens.spaceXs),
                              Text(
                                '${nearest.area} · ${nearest.distanceKm?.toStringAsFixed(1) ?? '—'} km away',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: tokens.spaceLg),
                  ],
                  if (state.kiosks.isEmpty)
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceXxl),
                        child: const Text(
                          'No kiosks have coordinates yet',
                          key: Key('kiosks_empty_text'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else if (visible.isEmpty)
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceXxl),
                        child: const Text(
                          'No kiosks match your search.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else ...[
                    Text(
                      state.locationAvailable
                          ? 'Kiosks sorted by distance'
                          : 'All kiosks',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SizedBox(height: tokens.spaceSm),
                    for (final kiosk in visible)
                      Padding(
                        padding: EdgeInsets.only(bottom: tokens.spaceSm),
                        child: Card(
                          child: ListTile(
                            key: Key('kiosk_item_${kiosk.id}'),
                            onTap: () => context.go('/kiosks/${kiosk.id}'),
                            leading: CircleAvatar(
                              backgroundColor: kiosk.isActive
                                  ? tokens.successContainer
                                  : AppColors.grey100,
                              child: Icon(
                                Icons.storefront_outlined,
                                color: kiosk.isActive
                                    ? tokens.success
                                    : AppColors.grey500,
                              ),
                            ),
                            title: Text(
                              kiosk.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              kiosk.distanceKm != null
                                  ? '${kiosk.area} · ${kiosk.distanceKm!.toStringAsFixed(1)} km'
                                  : kiosk.area,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                        ),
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
