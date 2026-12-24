import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:climora/models/city.dart';
import 'package:climora/models/units.dart';
import 'package:climora/state/cities.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/settings.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';

const _lagosNigeria = City(name: 'Lagos', lat: 6.4, lon: 3.4, country: 'NG');
const _lagosPortugal = City(name: 'Lagos', lat: 37.1, lon: -8.6, country: 'PT');
const _paris = City(name: 'Paris', lat: 48.85, lon: 2.35);

void main() {
  late FakeWorld world;
  late ProviderContainer container;

  setUp(() async {
    world = await FakeWorld.create();
    container = ProviderContainer.test(
      overrides: world.overrides,
      retry: (_, _) => null,
    );
  });

  tearDown(() => world.close());

  group('saved cities', () {
    List<City> saved() => container.read(savedCitiesProvider);
    SavedCitiesNotifier notifier() =>
        container.read(savedCitiesProvider.notifier);

    test('keeps cities that only share a name apart', () {
      notifier()
        ..add(_lagosNigeria)
        ..add(_lagosPortugal);
      expect(saved(), [_lagosNigeria, _lagosPortugal]);
    });

    test('does not save the same place twice', () {
      notifier()
        ..add(_paris)
        ..add(const City(name: 'Paris', lat: 48.86, lon: 2.32));
      expect(saved(), [_paris]);
    });

    test('an undone removal goes back where it was', () {
      notifier()
        ..add(_lagosNigeria)
        ..add(_paris)
        ..add(_lagosPortugal)
        ..remove(_paris);
      expect(saved(), [_lagosNigeria, _lagosPortugal]);
      notifier().restore(_paris, 1);
      expect(saved(), [_lagosNigeria, _paris, _lagosPortugal]);
    });

    test('are remembered', () {
      notifier().add(_lagosNigeria);
      expect(world.store.cities, [_lagosNigeria]);
    });
  });

  test('the unit is remembered, and changing it fetches nothing', () {
    container.read(unitsProvider.notifier).set(UnitSystem.imperial);
    expect(world.store.units, UnitSystem.imperial);
    expect(container.read(formatProvider).speedUnit, 'mph');
    expect(world.weather.requests, isEmpty);
  });

  test('one city failing leaves the others alone', () async {
    world.weather.current =
        (uri) =>
            uri.queryParameters['lat'] == '48.85'
                ? http.Response('{}', 500)
                : currentJson();
    container
      ..listen(cityWeatherProvider(_paris), (_, _) {})
      ..listen(cityWeatherProvider(_lagosNigeria), (_, _) {});
    await pumpEventQueue();
    expect(container.read(cityWeatherProvider(_paris)).hasError, isTrue);
    expect(container.read(cityWeatherProvider(_lagosNigeria)).hasValue, isTrue);
  });

  test('the device city reuses the name on the main screen', () async {
    container.listen(forecastProvider, (_, _) {});
    await pumpEventQueue();
    world.weather.requests.clear();
    final subscription = container.listen(
      deviceCityProvider.future,
      (_, _) {},
    );
    expect((await subscription.read())!.name, 'London');
    expect(world.weather.requests, isEmpty);
  });

  testWidgets('searches once, after typing stops', (tester) async {
    world.weather.direct = (_) => [placeJson('Paris')];
    for (final text in ['P', 'Pa', 'Par', 'Paris']) {
      final typed = container.listen(citySearchProvider(text), (_, _) {});
      await tester.pump(const Duration(milliseconds: 100));
      if (text != 'Paris') typed.close();
    }
    await tester.pump(searchDelay);
    await tester.pump();
    expect(world.weather.requests.map((uri) => uri.queryParameters['q']), [
      'Paris',
    ]);
    expect(
      container.read(citySearchProvider('Paris')).value!.single.name,
      'Paris',
    );
  });
}
