import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';

/// Reusable in-app OpenStreetMap card with a pin marker for kiosks and receipts.
///
/// Accepts an optional [tileProvider] so widget tests can supply an in-memory
/// tile provider without making network requests.
class SfgMapCard extends StatelessWidget {
  const SfgMapCard({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.label,
    this.height = 220,
    this.zoom = 15,
    this.tileProvider,
  });

  final double latitude;
  final double longitude;
  final String label;
  final double height;
  final double zoom;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: point,
                initialZoom: zoom,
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
                    Marker(
                      point: point,
                      width: 44,
                      height: 44,
                      child: Tooltip(
                        message: label,
                        child: const Icon(
                          Icons.location_on,
                          key: Key('sfg_map_pin'),
                          color: AppColors.door,
                          size: 40,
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
