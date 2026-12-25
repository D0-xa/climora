import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart';
import 'package:hive_ce/hive.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/settings_store.dart';
import 'package:climora/state/services.dart';

import 'fake_weather.dart';

class FakeLocation implements DeviceLocation {
  LocationReading reading = (position: (lat: 51.5, lon: -0.12), problem: null);
  int reads = 0;

  /// How many of the [reads] could show the system's permission dialog.
  int asks = 0;

  /// How long each reading takes.
  Duration delay = Duration.zero;
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  void fail(LocationProblem problem) =>
      reading = (position: null, problem: problem);

  @override
  Future<LocationReading> read({required bool ask}) async {
    reads++;
    if (ask) asks++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return reading;
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

/// The whole app's outside world, faked.
class FakeWorld {
  FakeWorld._(this._box) : store = SettingsStore(_box);

  /// Uses an in-memory box: real file writes never finish under the fake clock
  /// in `testWidgets`.
  static Future<FakeWorld> create() async => FakeWorld._(
    await Hive.openBox(SettingsStore.boxName, bytes: Uint8List(0)),
  );

  final Box<dynamic> _box;
  final SettingsStore store;
  final weather = FakeOpenWeather();
  final location = FakeLocation();
  DateTime now = testNow;

  late final List<Override> overrides = [
    settingsStoreProvider.overrideWithValue(store),
    openWeatherApiProvider.overrideWithValue(weather.api),
    deviceLocationProvider.overrideWithValue(location),
    nowProvider.overrideWithValue(() => now),
  ];

  Future<void> close() => _box.close();
}
