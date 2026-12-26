import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' show Image, encodeJpg;

import 'package:climora/data/device_location.dart';
import 'package:climora/data/feedback_api.dart';
import 'package:climora/data/settings_store.dart';
import 'package:climora/state/services.dart';

import 'fake_weather.dart';

class FakeLocation implements DeviceLocation {
  FakeLocation(this._now);

  final DateTime Function() _now;
  ({Coordinates? position, LocationProblem? problem}) reading = (
    position: (lat: 51.5, lon: -0.12),
    problem: null,
  );

  /// How long ago the phone measured the position.
  Duration age = Duration.zero;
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
    return (
      position: reading.position,
      measuredAt: reading.position == null ? null : _now().subtract(age),
      problem: reading.problem,
    );
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

/// A picture that was picked: a wide JPEG.
final testPicture = encodeJpg(Image(width: 160, height: 90));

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
  late final location = FakeLocation(() => now);

  final feedback = <http.Request>[];

  /// What the feedback script says.
  http.Response Function() feedbackAnswer =
      () => http.Response('{"ok":true}', 200);

  /// What the user picks as a screenshot. Null if they go back.
  Future<Uint8List?> Function() screenshot = () async => null;
  final links = <Uri>[];

  /// What the launch screens were set to, oldest first. Null follows the phone.
  final launchThemes = <bool?>[];

  /// Whether the phone has an app for links.
  bool canOpenLinks = true;
  DateTime now = testNow;

  late final List<Override> overrides = [
    settingsStoreProvider.overrideWithValue(store),
    openWeatherApiProvider.overrideWithValue(weather.api),
    deviceLocationProvider.overrideWithValue(location),
    nowProvider.overrideWithValue(() => now),
    feedbackApiProvider.overrideWithValue(
      FeedbackApi(
        proxy: Uri.parse('https://proxy.example'),
        client: MockClient((request) async {
          feedback.add(request);
          return feedbackAnswer();
        }),
      ),
    ),
    pickScreenshotProvider.overrideWithValue(() => screenshot()),
    appInfoProvider.overrideWith(
      (ref) async => (version: '1.2.3 (4)', system: 'Android 17'),
    ),
    launchThemeProvider.overrideWithValue(
      (isNight) async => launchThemes.add(isNight),
    ),
    openLinkProvider.overrideWithValue((link) async {
      links.add(link);
      return canOpenLinks;
    }),
  ];

  Future<void> close() => _box.close();
}
