import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

import 'package:climora/data/settings_store.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/units.dart';

void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('climora_test');
    Hive.init(folder.path);
  });

  tearDown(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });

  Future<SettingsStore> open() async =>
      SettingsStore(await Hive.openBox<dynamic>(SettingsStore.boxName));

  test(
    'reads what the hive package saved, before hive_ce replaced it',
    () async {
      await File(
        'test/fixtures/hive_2.2.3.hive',
      ).copy('${folder.path}/${SettingsStore.boxName}.hive');
      final store = await open();

      expect(store.units, Units.imperial);
      expect(store.cities, const [
        City(
          name: 'Lagos',
          lat: 6.4,
          lon: 3.4,
          state: 'Lagos State',
          country: 'NG',
        ),
        City(name: 'Kraków', lat: 50, lon: 19.94, country: 'PL'),
      ]);
      expect(store.lastPosition, (lat: 51.5, lon: -0.12));
    },
  );

  test('keeps everything after closing', () async {
    const paris = City(name: 'Paris', lat: 48.85, lon: 2.35, country: 'FR');
    final before = await open();
    const units = Units(wind: WindUnit.knots, pressure: PressureUnit.mmHg);
    await before.saveUnits(units);
    await before.saveTheme(ThemeChoice.dark);
    await before.saveClock(ClockChoice.twelveHour);
    await before.saveCities(const [paris]);
    await before.saveLastPosition((lat: 10, lon: 20));
    final forecast = (
      city: paris,
      picked: true,
      oneCall: '{"a":1}',
      hourly: null,
      air: '{"list":[]}',
      fetchedAt: DateTime(2026, 12, 24, 14, 20),
    );
    await before.saveForecast(forecast);
    await Hive.close();

    final after = await open();
    expect(after.units, units);
    expect(after.theme, ThemeChoice.dark);
    expect(after.clock, ClockChoice.twelveHour);
    expect(after.cities, const [paris]);
    expect(after.lastPosition, (lat: 10.0, lon: 20.0));
    expect(after.forecast, forecast);
  });

  test('reads a forecast from before there was air quality', () async {
    final store = await open();
    await Hive.box<dynamic>(SettingsStore.boxName).put('forecast', {
      'city': {'name': 'Paris', 'lat': 48.85, 'lon': 2.35},
      'picked': false,
      'oneCall': '{}',
      'hourly': null,
      'fetchedAt': 1,
    });
    expect(store.forecast!.city.name, 'Paris');
    expect(store.forecast!.air, isNull);
  });

  test('ignores a forecast saved in another shape', () async {
    final store = await open();
    final box = Hive.box<dynamic>(SettingsStore.boxName);
    for (final value in [
      'text',
      const <String, Object>{},
      {'city': 'Paris', 'picked': true, 'oneCall': '', 'fetchedAt': 1},
    ]) {
      await box.put('forecast', value);
      expect(store.forecast, isNull);
    }
  });

  test('an unknown choice falls back to the default', () async {
    final store = await open();
    final box = Hive.box<dynamic>(SettingsStore.boxName);
    await box.put('theme', 'sepia');
    await box.put('units', {'temperature': 'kelvin', 'wind': 'mph'});
    expect(store.theme, ThemeChoice.device);
    expect(store.units, const Units(wind: WindUnit.mph));
  });

  test('starts empty', () async {
    final store = await open();
    expect(store.units, Units.metric);
    expect(store.theme, ThemeChoice.device);
    expect(store.clock, ClockChoice.device);
    expect(store.cities, isEmpty);
    expect(store.lastPosition, isNull);
    expect(store.forecast, isNull);
  });
}
