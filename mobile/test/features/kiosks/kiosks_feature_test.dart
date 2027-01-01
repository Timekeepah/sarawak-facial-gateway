import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/fake_kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';
import 'package:sfg_mobile/features/kiosks/data/location_service.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosk_detail_screen.dart';
import 'package:sfg_mobile/features/kiosks/presentation/kiosks_screen.dart';

import '../../helpers/fake_tile_provider.dart';

void main() {
  group('F4 kiosks GPS, search, and map', () {
    test(
      'location on sorts kiosks ascending by distance and search filters',
      () async {
        final cubit = KioskCubit(
          kioskRepository: FakeKioskRepository(),
          locationService: FakeLocationService(
            result: const LocationLookupResult(
              status: LocationLookupStatus.available,
              latitude: 1.5533,
              longitude: 110.3592,
            ),
          ),
        );
        addTearDown(cubit.close);

        await cubit.loadKiosks();
        expect(cubit.state.locationAvailable, isTrue);
        expect(cubit.state.kiosks.first.id, 'SFG-KIOSK-001');
        expect(cubit.state.kiosks.first.distanceKm, isNotNull);

        cubit.updateSearch('Sibu');
        expect(cubit.state.filteredKiosks.length, 1);
        expect(cubit.state.filteredKiosks.first.id, 'kiosk-sbu-01');
      },
    );

    testWidgets('location off shows unsorted list with hint banner', (
      tester,
    ) async {
      final cubit = KioskCubit(
        kioskRepository: FakeKioskRepository(),
        locationService: FakeLocationService(
          result: const LocationLookupResult(
            status: LocationLookupStatus.serviceDisabled,
          ),
        ),
      );
      addTearDown(cubit.close);
      await cubit.loadKiosks();

      await tester.pumpWidget(
        BlocProvider<KioskCubit>.value(
          value: cubit,
          child: MaterialApp(theme: AppTheme.light, home: const KiosksScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('kiosks_location_hint')), findsOneWidget);
      expect(find.text('Demo Market Square Kiosk'), findsOneWidget);
    });

    testWidgets('empty list shows exact coordinates message', (tester) async {
      final cubit = KioskCubit(
        kioskRepository: FakeKioskRepository(kiosks: const []),
        locationService: FakeLocationService(),
      );
      addTearDown(cubit.close);
      await cubit.loadKiosks();

      await tester.pumpWidget(
        BlocProvider<KioskCubit>.value(
          value: cubit,
          child: MaterialApp(theme: AppTheme.light, home: const KiosksScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No kiosks have coordinates yet'), findsOneWidget);
    });

    testWidgets('kiosk detail renders map pin and distance chip', (
      tester,
    ) async {
      final repo = FakeKioskRepository();
      final cubit = KioskCubit(
        kioskRepository: repo,
        locationService: FakeLocationService(
          result: const LocationLookupResult(
            status: LocationLookupStatus.available,
            latitude: 1.5533,
            longitude: 110.3592,
          ),
        ),
      );
      addTearDown(cubit.close);
      await cubit.loadKiosks();

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [RepositoryProvider<KioskRepository>.value(value: repo)],
          child: BlocProvider<KioskCubit>.value(
            value: cubit,
            child: MaterialApp(
              theme: AppTheme.light,
              home: KioskDetailScreen(
                kioskId: 'SFG-KIOSK-001',
                tileProvider: FakeTileProvider(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sfg_map_pin')), findsOneWidget);
      expect(find.byKey(const Key('kiosk_detail_distance')), findsOneWidget);
    });
  });
}
