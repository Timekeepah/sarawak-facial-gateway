import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/feature_placeholder_view.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';

class KiosksScreen extends StatelessWidget {
  const KiosksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearest kiosk')),
      body: BlocBuilder<KioskCubit, KioskState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null) {
            return Center(child: Text(state.errorMessage!));
          }

          final nearest = state.nearest;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const FeaturePlaceholderBanner(
                eyebrow: 'GPS integration pending',
                description: 'Distances below use a static reference coordinate. Device location permissions and live GPS wiring plug into KioskCubit next.',
                icon: Icons.gps_fixed_outlined,
              ),
              const SizedBox(height: 18),
              if (nearest != null)
                Card(
                  color: AppColors.orange50,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NEAREST ACTIVE KIOSK (DEMO)',
                          style: TextStyle(
                            color: AppColors.orange800,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          nearest.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${nearest.area} · ${nearest.distanceKm?.toStringAsFixed(1) ?? '—'} km away',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Text(
                'All kiosks',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              for (final kiosk in state.kiosks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: kiosk.isActive
                            ? AppColors.greenSoft
                            : AppColors.grey100,
                        child: Icon(
                          Icons.storefront_outlined,
                          color: kiosk.isActive
                              ? AppColors.green
                              : AppColors.grey500,
                        ),
                      ),
                      title: Text(
                        kiosk.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(kiosk.area),
                      trailing: Chip(
                        label: Text(kiosk.isActive ? 'Active' : 'Offline'),
                        backgroundColor: kiosk.isActive
                            ? AppColors.greenSoft
                            : AppColors.grey100,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: kiosk.isActive
                              ? AppColors.green
                              : AppColors.grey700,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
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
