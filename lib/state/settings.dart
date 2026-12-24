import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/units.dart';

import 'services.dart';

final unitsProvider = NotifierProvider<UnitsNotifier, UnitSystem>(
  UnitsNotifier.new,
);

class UnitsNotifier extends Notifier<UnitSystem> {
  @override
  UnitSystem build() => ref.watch(settingsStoreProvider).units;

  void set(UnitSystem units) {
    state = units;
    ref.read(settingsStoreProvider).saveUnits(units);
  }
}

final formatProvider = Provider((ref) => WeatherFormat(ref.watch(unitsProvider)));
