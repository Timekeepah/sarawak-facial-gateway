import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sfg_mobile/features/kiosks/bloc/kiosk_cubit.dart';
import 'package:sfg_mobile/features/kiosks/data/kiosk_repository.dart';

class Kiosks extends Mock implements KioskRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    '6 delayed startup list cannot erase a successful post-login reload',
    () async {
      final source = Kiosks();
      final first = Completer<List<KioskLocation>>();
      when(() => source.listKiosks()).thenAnswer((_) => first.future);
      final cubit = KioskCubit(kioskRepository: source);
      addTearDown(cubit.close);
      final pending = cubit.loadKiosks(latitude: 1, longitude: 2);
      await pumpEventQueue();
      when(() => source.listKiosks()).thenAnswer(
        (_) async => [
          const KioskLocation(
            id: 'k',
            name: 'Demo',
            area: 'Fixture',
            latitude: 1,
            longitude: 2,
            isActive: true,
          ),
        ],
      );
      await cubit.loadKiosks(latitude: 1, longitude: 2);
      expect(cubit.state.kiosks.single.id, 'k');
      first.complete([]);
      await pending;
      expect(cubit.state.kiosks.map((k) => k.id), ['k']);
    },
  );
}
