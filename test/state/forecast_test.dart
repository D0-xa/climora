import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:climora/data/device_location.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/data/weather_repository.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';

const _paris = City(name: 'Paris', lat: 48.85, lon: 2.35);

/// Lets a test decide when each forecast arrives.
class _SlowRepository extends WeatherRepository {
  _SlowRepository(super.api, {required super.store})
    : super(now: () => testNow);

  final pending = <String, Completer<void>>{};

  @override
  Future<Forecast> forecast({
    required double lat,
    required double lon,
    City? city,
  }) async {
    if (city != null) {
      await (pending[city.name] = Completer<void>()).future;
    }
    return super.forecast(lat: lat, lon: lon, city: city);
  }
}

void main() {
  // For the phone's language and clock.
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWorld world;
  late ProviderContainer container;

  ForecastState state() => container.read(forecastProvider);
  ForecastNotifier notifier() => container.read(forecastProvider.notifier);
  int oneCalls() =>
      world.weather.paths.where((p) => p.contains('onecall')).length;

  setUp(() async {
    world = await FakeWorld.create();
    container = ProviderContainer.test(
      overrides: world.overrides,
      retry: (_, _) => null,
    );
  });

  tearDown(() => world.close());

  Future<void> start() async {
    state();
    await pumpEventQueue();
  }

  test('starts with the device location', () async {
    expect(state().isLoading, isTrue);
    await start();
    expect(state().isLoading, isFalse);
    expect(state().forecast!.city.name, 'London');
    expect(state().city, isNull);
    expect(world.store.lastPosition, (lat: 51.5, lon: -0.12));
  });

  test('uses the last known position when the device is not found', () async {
    await world.store.saveLastPosition((lat: 10, lon: 20));
    world.location.fail(LocationProblem.serviceOff);
    await start();
    expect(state().forecast, isNotNull);
    expect(world.weather.requests.first.queryParameters['lat'], '10.0');
  });

  test('asks for a location when there never was one', () async {
    world.location.fail(LocationProblem.permissionNeeded);
    await start();
    expect(state().needsLocation, isTrue);
    expect(world.location.asks, 0);
    expect(world.weather.requests, isEmpty);
  });

  test('a refresh within 10 minutes makes no requests', () async {
    await start();
    world.now = testNow.add(const Duration(minutes: 9));
    world.weather.requests.clear();
    await notifier().refresh();
    expect(world.weather.requests, isEmpty);
  });

  test('only a real move makes a fresh forecast stale', () async {
    await start();
    // About 2 km, which an approximate location can jump by itself.
    world.location.reading = (
      position: (lat: 51.518, lon: -0.12),
      problem: null,
    );
    await notifier().refresh();
    expect(oneCalls(), 1);

    world.location.reading = (
      position: (lat: 51.55, lon: -0.12),
      problem: null,
    );
    await notifier().refresh();
    expect(oneCalls(), 2);
  });

  test('only looks up the name of a new place', () async {
    int lookups() =>
        world.weather.paths.where((p) => p.contains('reverse')).length;
    world.weather.reverse = (_) => http.Response('{}', 500);
    await start();
    expect(state().forecast!.city.name, 'Hourly name');

    // That was a stand-in, so it tries again.
    world.weather.reverse = (_) => [placeJson('London')];
    world.now = testNow.add(const Duration(minutes: 15));
    await notifier().refresh();
    expect(state().forecast!.city.name, 'London');
    expect(lookups(), 2);

    world.now = testNow.add(const Duration(minutes: 30));
    await notifier().refresh();
    expect(state().forecast!.city.name, 'London');
    expect(oneCalls(), 3);
    expect(lookups(), 2);
  });

  test('a refresh after 10 minutes, or in a new hour, fetches', () async {
    await start();
    world.now = testNow.add(const Duration(minutes: 11));
    await notifier().refresh();
    expect(oneCalls(), 2);

    world.now = DateTime.utc(2026, 12, 24, 14, 58);
    await notifier().refresh();
    world.now = DateTime.utc(2026, 12, 24, 15, 1);
    await notifier().refresh();
    expect(oneCalls(), 4);
  });

  test('a failure keeps the old weather, and a retry really retries', () async {
    await start();
    final london = state().forecast;

    world.weather.oneCall = (_) => http.Response('{}', 500);
    await notifier().show(_paris);
    expect(state().failure, WeatherFailure.server);
    expect(state().forecast, same(london));
    expect(state().city, isNull);

    world.weather.oneCall = (_) => oneCallJson();
    await notifier().show(_paris);
    expect(state().failure, isNull);
    expect(state().forecast!.city, _paris);
  });

  group('the next launch', () {
    /// A new container on the same storage, like closing and opening the app.
    Future<void> relaunch() async {
      container = ProviderContainer.test(
        overrides: world.overrides,
        retry: (_, _) => null,
      );
      world.weather.requests.clear();
      state();
    }

    test('shows the saved weather at once, then replaces it', () async {
      await start();
      world.now = testNow.add(const Duration(minutes: 30));
      await relaunch();
      expect(state().forecast!.city.name, 'London');
      expect(state().isLoading, isFalse);

      await pumpEventQueue();
      expect(oneCalls(), 1);
      expect(state().forecast!.fetchedAt, world.now);
    });

    test('makes no requests while the saved weather is fresh', () async {
      await start();
      await relaunch();
      await pumpEventQueue();
      expect(world.weather.requests, isEmpty);
    });

    test('opens where the device is, not with a picked city', () async {
      await start();
      await notifier().show(_paris);
      await relaunch();
      await pumpEventQueue();
      expect(state().forecast!.city.name, 'London');
    });

    test('opens with the picked city while there is no location', () async {
      world.location.fail(LocationProblem.permissionNeeded);
      await start();
      await notifier().show(_paris);
      world.now = testNow.add(const Duration(days: 2));
      await relaunch();
      expect(state().forecast, isNull);
      await pumpEventQueue();
      expect(state().forecast!.city, _paris);
      expect(state().city, _paris);

      world.location.reading = (
        position: (lat: 51.5, lon: -0.12),
        problem: null,
      );
      await relaunch();
      await pumpEventQueue();
      expect(state().forecast!.city.name, 'London');
      expect(state().city, isNull);
    });
  });

  group('makes no needless requests', () {
    test('when going back to a place within 10 minutes', () async {
      await start();
      await notifier().show(_paris);
      expect(oneCalls(), 2);
      world.weather.requests.clear();

      await notifier().showDeviceLocation();
      expect(state().forecast!.city.name, 'London');
      expect(state().city, isNull);
      await notifier().show(_paris);
      expect(state().forecast!.city, _paris);
      expect(state().city, _paris);
      expect(world.weather.requests, isEmpty);

      world.now = testNow.add(const Duration(minutes: 11));
      await notifier().showDeviceLocation();
      expect(state().forecast!.fetchedAt, world.now);
      expect(oneCalls(), 1);
    });

    test('when the user moved on before the answer', () async {
      await start();
      unawaited(notifier().show(_paris));
      await notifier().showDeviceLocation();
      await pumpEventQueue();
      expect(state().forecast!.city.name, 'London');
      expect(oneCalls(), 2);
      await notifier().show(_paris);
      expect(state().forecast!.city, _paris);
      expect(oneCalls(), 2);
    });

    test('when refreshing during an update', () async {
      await start();
      world.now = testNow.add(const Duration(minutes: 20));
      world.weather
        ..requests.clear()
        ..delay = const Duration(milliseconds: 50);
      unawaited(notifier().refreshOnReturn());
      await pumpEventQueue();
      expect(state().isUpdating, isTrue);
      await Future.wait([notifier().refresh(), notifier().refresh()]);
      expect(state().forecast!.fetchedAt, world.now);
      expect(oneCalls(), 1);
    });

    test('after a failure to go back to the device', () async {
      await start();
      await notifier().show(_paris);
      world
        ..now = testNow.add(const Duration(minutes: 20))
        ..weather.requests.clear()
        ..weather.oneCall = (_) => http.Response('{}', 500);
      await notifier().showDeviceLocation();
      await pumpEventQueue();
      expect(state().failure, WeatherFailure.server);
      expect(state().forecast!.city, _paris);
      expect(oneCalls(), 1);
    });

    test('for the name of a place without one', () async {
      world.weather.reverse = (_) => <Object>[];
      await start();
      world.now = testNow.add(const Duration(minutes: 20));
      await notifier().refresh();
      expect(oneCalls(), 2);
      expect(world.weather.paths.where((p) => p.contains('reverse')), [
        '/geo/1.0/reverse',
      ]);
    });
  });

  test('a picked city next to the device is not mistaken for it', () async {
    const near = City(name: 'Soho', lat: 51.51, lon: -0.13, country: 'GB');
    await start();
    await notifier().show(near);
    await notifier().show(_paris);
    await notifier().showDeviceLocation();
    expect(state().forecast!.city.name, 'London');
  });

  test('refreshing keeps showing the picked city', () async {
    await start();
    await notifier().show(_paris);
    world.now = testNow.add(const Duration(minutes: 20));
    await notifier().refresh();
    expect(state().forecast!.city, _paris);
    expect(state().forecast!.fetchedAt, world.now);
  });

  test('a slow answer cannot replace a newer choice', () async {
    final repository = _SlowRepository(
      world.weather.api,
      store: world.store,
    );
    container = ProviderContainer.test(
      overrides: [
        ...world.overrides,
        weatherRepositoryProvider.overrideWithValue(repository),
      ],
    );
    await start();

    const tokyo = City(name: 'Tokyo', lat: 35.7, lon: 139.7);
    unawaited(notifier().show(_paris));
    unawaited(notifier().show(tokyo));
    await pumpEventQueue();
    repository.pending['Tokyo']!.complete();
    await pumpEventQueue();
    repository.pending['Paris']!.complete();
    await pumpEventQueue();

    expect(state().forecast!.city, tokyo);
    expect(state().isLoading, isFalse);
  });
}
