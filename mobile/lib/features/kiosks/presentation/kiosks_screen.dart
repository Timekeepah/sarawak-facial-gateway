import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_labeled_field.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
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

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.all(tokens.spaceMd),
                children: [
                  SfgLabeledField(
                    label: 'Search kiosks by name',
                    fieldKey: const Key('kiosks_search_field'),
                    hintText: 'Enter kiosk name or area',
                    prefixIcon: const Icon(Icons.search),
                    onChanged: (value) =>
                        context.read<KioskCubit>().updateSearch(value),
                  ),
                  SizedBox(height: tokens.spaceMd),
                  if (state.locationHint != null) ...[
                    SfgStatusBanner(
                      key: const Key('kiosks_location_hint'),
                      tone: SfgStatusTone.warning,
                      icon: Icons.location_off_outlined,
                      message: state.locationHint!,
                      trailing: TextButton(
                        onPressed: () =>
                            context.read<KioskCubit>().openLocationSettings(),
                        child: const Text('Settings'),
                      ),
                    ),
                    SizedBox(height: tokens.spaceMd),
                  ],
                  if (nearest != null && state.searchQuery.trim().isEmpty) ...[
                    Card(
                      color: tokens.warningContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusLg),
                        side: BorderSide(
                          color: tokens.warning.withValues(alpha: 0.3),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(tokens.radiusLg),
                        onTap: () => context.go('/kiosks/${nearest.id}'),
                        child: Padding(
                          padding: EdgeInsets.all(tokens.spaceMd),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.near_me_outlined,
                                    size: 16,
                                    color: tokens.warning,
                                  ),
                                  SizedBox(width: tokens.spaceXs),
                                  Text(
                                    'NEAREST ACTIVE KIOSK',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: tokens.warning,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                        ),
                                  ),
                                ],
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
                    const SfgListStateView.empty(
                      icon: Icons.location_off_outlined,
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
                                  : tokens.disabledContainer,
                              child: Icon(
                                kiosk.isActive
                                    ? Icons.storefront_outlined
                                    : Icons.storefront,
                                color: kiosk.isActive
                                    ? tokens.success
                                    : tokens.disabled,
                              ),
                            ),
                            title: Text(
                              kiosk.name,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kiosk.distanceKm != null
                                      ? '${kiosk.area} · ${kiosk.distanceKm!.toStringAsFixed(1)} km'
                                      : kiosk.area,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: tokens.spaceXs),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      kiosk.isActive
                                          ? Icons.check_circle_outline
                                          : Icons.pause_circle_outline,
                                      size: 14,
                                      color: kiosk.isActive
                                          ? tokens.success
                                          : AppColors.grey700,
                                    ),
                                    SizedBox(width: tokens.spaceXs),
                                    Text(
                                      kiosk.isActive ? 'Active' : 'Unavailable',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: kiosk.isActive
                                                ? tokens.success
                                                : AppColors.grey700,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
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
