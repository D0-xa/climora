import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:climora/data/open_weather_api.dart' show Json;
import 'package:climora/data/weather_exception.dart';
import 'package:climora/data/weather_repository.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/next_hour.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';

void main() {
  late FakeWorld world;
  late FakeOpenWeather fake;
  late WeatherRepository repository;

  setUp(() async {
    world = await FakeWorld.create();
    fake = world.weather;
    repository = WeatherRepository(
      fake.api,
      store: world.store,
      now: () => world.now,
    );
  });

  tearDown(() => world.close());

  Future<Forecast> load({City? city}) =>
      repository.forecast(lat: 51.5, lon: -0.12, city: city);

  group('a saved forecast', () {
    test('comes back as it was', () async {
      final forecast = await load();
      await repository.save(forecast, picked: false);

      final saved = repository.saved();
      expect(saved.picked, isNull);
      expect(saved.forecast!.city, forecast.city);
      expect(saved.forecast!.current.temp, forecast.current.temp);
      expect(saved.forecast!.days, hasLength(8));
      expect(saved.forecast!.days[2].hours, hasLength(24));
      expect(saved.forecast!.air, hasLength(96));
      expect(
        saved.forecast!.fetchedAt.isAtSameMomentAs(forecast.fetchedAt),
        isTrue,
      );
    });

    test('leaves out what has passed, also after midnight', () async {
      await repository.save(await load(), picked: false);
      world.now = DateTime.utc(2026, 12, 25, 2, 30);

      final Forecast(:days, :current) = repository.saved().forecast!;
      expect(days, hasLength(7));
      expect(days.first.date.day, 25);
      expect(days.first.hours, hasLength(24));
      expect(days.first.hours.first.time, DateTime.utc(2026, 12, 25, 2));
      expect(current.conditions.sunrise!.day, 25);
    });

    test('is not shown after a day, but its city is remembered', () async {
      const paris = City(name: 'Paris', lat: 48.8, lon: 2.3);
      await repository.save(await load(city: paris), picked: true);

      world.now = testNow.add(const Duration(hours: 23, minutes: 59));
      expect(repository.saved().forecast, isNotNull);
      for (final age in const [Duration(hours: 24), Duration(hours: -1)]) {
        world.now = testNow.add(age);
        expect(repository.saved(), (picked: paris, forecast: null));
      }
    });

    test('works without the hourly forecast', () async {
      fake.hourly = (_) => http.Response('{}', 500);
      await repository.save(await load(), picked: false);
      expect(repository.saved().forecast!.days.first.hours, hasLength(24));
    });

    test('that cannot be read is ignored', () async {
      const city = City(name: 'Paris', lat: 48.8, lon: 2.3);
      for (final text in ['', '[]', '{}', '{"current":']) {
        await world.store.saveForecast((
          city: city,
          picked: false,
          oneCall: text,
          hourly: null,
          air: null,
          fetchedAt: testNow,
        ));
        expect(repository.saved(), (picked: null, forecast: null));
      }
    });
  });

  group('forecast', () {
    test('names the place at the coordinates', () async {
      final forecast = await load();
      expect(forecast.city.name, 'London');
      expect(forecast.city.region, 'England, GB');
      expect(fake.requests, hasLength(4));
    });

    test('a known city is not looked up again', () async {
      const city = City(name: 'Paris', lat: 48.8, lon: 2.3);
      final forecast = await load(city: city);
      expect(forecast.city, city);
      expect(fake.requests, hasLength(3));
    });

    test('a place without a name still has weather', () async {
      fake.reverse = (_) => [];
      expect((await load()).city.name, 'Hourly name');

      fake.hourly = (_) => http.Response('{}', 500);
      expect((await load()).city.name, 'Current location');
    });

    test('works without the hourly endpoint', () async {
      fake.hourly = (_) => http.Response('{}', 500);
      final forecast = await load();
      expect(forecast.days[0].hours, hasLength(24));
      expect(forecast.days[1].hours, hasLength(24));
      expect(forecast.days[2].hours, isEmpty);
    });

    test('fails when One Call fails', () async {
      fake.oneCall = (_) => http.Response('{}', 500);
      await expectLater(load(), throwsA(isA<WeatherException>()));
    });

    test('unexpected data is reported as bad data', () async {
      fake.oneCall = (_) => {'current': 'nope'};
      await expectLater(
        load(),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.failure,
            'failure',
            WeatherFailure.badData,
          ),
        ),
      );
    });

    test('today has the next 24 hours, starting now', () async {
      final today = (await load()).days.first.hours;
      expect(today, hasLength(24));
      expect(today.first.time, DateTime.utc(2026, 12, 24, 14));
      expect(today.last.time, DateTime.utc(2026, 12, 25, 13));
    });

    test('later days have their own hours, while they are complete', () async {
      final days = (await load()).days;
      for (final day in days.sublist(1, 4)) {
        expect(day.hours, hasLength(24));
        expect(day.hours.first.time.hour, 0);
        expect(day.hours.map((h) => h.time.day).toSet(), {day.date.day});
      }
      // The forecast ends partway through this one.
      expect(days[4].hours, isEmpty);
    });

    test('days keep their own hours just before midnight', () async {
      // The hourly endpoint already starts on the next day by now.
      final late = DateTime.utc(2026, 12, 24, 23, 30);
      fake
        ..oneCall = ((_) => oneCallJson(now: late))
        ..hourly = ((_) => hourlyJson(now: late));
      final days = (await load()).days;
      expect(days[1].date.day, 25);
      expect(days[1].hours.first.time, DateTime.utc(2026, 12, 25));
      expect(days[3].hours.first.time, DateTime.utc(2026, 12, 27));
    });

    test('times are local to the place', () async {
      fake.oneCall =
          (_) => oneCallJson(timezone: 'Asia/Kolkata', offset: 19800);
      final forecast = await load();
      expect(forecast.days.first.hours.first.time.hour, 19);
      expect(forecast.days.first.hours.first.time.minute, 30);
      expect(forecast.days[1].hours, hasLength(24));
    });

    test('an unknown timezone falls back to the offset', () async {
      fake.oneCall = (_) => oneCallJson(timezone: 'Mars/Base', offset: 7200);
      expect((await load()).days.first.hours.first.time.hour, 16);
    });

    test('handles a clock change during the forecast', () async {
      // UK clocks go forward at 01:00 UTC on 28 March 2027.
      final before = DateTime.utc(2027, 3, 27, 10);
      fake
        ..oneCall = ((_) => oneCallJson(now: before))
        ..hourly = ((_) => hourlyJson(now: before));
      final days = (await load()).days;
      expect(days[1].hours, hasLength(23));
      expect(days[1].conditions.sunrise!.hour, 9);
    });
  });

  group('precipitation', () {
    test('counts snow', () async {
      fake
        ..oneCall =
            ((_) => oneCallJson(
              day: {'snow': 20},
              hour: {
                'snow': {'1h': 2},
              },
            ))
        ..hourly =
            ((_) => hourlyJson(
              hour: {
                'snow': {'1h': 1.5},
              },
            ));
      final days = (await load()).days;
      expect(days.first.precipitation, 20);
      expect(days.first.hours.first.precipitation, 2);
      expect(days[3].hours.first.precipitation, 1.5);
    });

    test('adds rain and snow together', () async {
      fake.oneCall = (_) => oneCallJson(day: {'rain': 1.5, 'snow': 2});
      expect((await load()).days.first.precipitation, 3.5);
    });

    test('is zero when neither is reported', () async {
      expect((await load()).days.first.precipitation, 0);
    });
  });

  group('the next hour', () {
    const rain = {
      'rain': {'1h': 1.2},
    };
    const snow = {
      'snow': {'1h': 1.2},
    };

    Future<Forecast> withMinutes({
      Json current = const {},
      Json hour = const {},
    }) {
      fake.oneCall =
          (_) => oneCallJson(
            minutes: List.filled(60, 1),
            current: current,
            hour: hour,
          );
      return load();
    }

    test('is rain or snow, whichever comes first', () async {
      for (final (current, hour, kind) in [
        (rain, snow, PrecipitationKind.rain),
        (snow, rain, PrecipitationKind.snow),
        (const <String, dynamic>{}, snow, PrecipitationKind.snow),
        ({...rain, ...snow}, rain, PrecipitationKind.both),
        // When nothing says, the temperature decides.
        ({'temp': 5}, const <String, dynamic>{}, PrecipitationKind.rain),
        ({'temp': -5}, const <String, dynamic>{}, PrecipitationKind.snow),
      ]) {
        final forecast = await withMinutes(current: current, hour: hour);
        expect(forecast.minutes, hasLength(60));
        expect(forecast.minutesKind, kind, reason: '$current, $hour');
      }
    });

    test('is left out when some of it is missing or broken', () async {
      for (final minutely in [
        null,
        'none',
        [
          {'precipitation': 1},
          {'dt': 5},
        ],
        ['nonsense'],
      ]) {
        fake.oneCall = (_) => {...oneCallJson(), 'minutely': minutely};
        expect((await load()).minutes, isEmpty, reason: '$minutely');
      }
    });

    test('works by age, so a wrong phone clock does not matter', () async {
      world.now = testNow.add(const Duration(hours: 5));
      final forecast = await withMinutes();
      expect(forecast.nextHourAt(Duration.zero)!.minutes, hasLength(60));
      const age = Duration(minutes: 20, seconds: 59);
      expect(forecast.nextHourAt(age)!.minutes, hasLength(40));
      expect(forecast.nextHourAt(-age)!.minutes, hasLength(60));
      expect(forecast.nextHourAt(const Duration(days: 1)), isNull);
    });
  });

  test('polar places have no sunrise or sunset', () async {
    // The API drops the times from `current`, but sends 0 in `daily`.
    fake.oneCall = (_) {
      final json = oneCallJson(day: {'sunrise': 0, 'sunset': 0});
      (json['current'] as Map)
        ..remove('sunrise')
        ..remove('sunset');
      return json;
    };
    final forecast = await load();
    expect(forecast.current.conditions.sunrise, isNull);
    expect(forecast.days.first.conditions.sunset, isNull);
  });

  test('missing optional readings do not break the forecast', () async {
    fake.oneCall = (_) {
      final json = oneCallJson();
      for (final day in json['daily'] as List) {
        (day as Map)
          ..remove('summary')
          ..remove('uvi')
          ..remove('wind_deg')
          ..remove('pop');
      }
      return json;
    };
    expect((await load()).days.first.summary, '');
  });

  group('search', () {
    test('each result keeps its own name and country', () async {
      fake.direct =
          (_) => [
            placeJson('Lagos', lat: 6.4, lon: 3.4, country: 'NG'),
            placeJson('Lagos', lat: 37.1, lon: -8.6, country: 'PT'),
          ];
      final cities = await repository.search('Lagos');
      expect(cities.map((c) => c.region), ['NG', 'PT']);
    });

    test('drops repeats of the same place', () async {
      // What the API really returns for Paris.
      Object paris(double lat, double lon, String state, String country) =>
          placeJson('Paris', lat: lat, lon: lon, state: state, country: country);
      fake.direct =
          (_) => [
            paris(48.8588897, 2.3200410, 'Ile-de-France', 'FR'),
            paris(48.8534951, 2.3483915, 'Ile-de-France', 'FR'),
            paris(33.6617962, -95.555513, 'Texas', 'US'),
            paris(48.8588897, 2.3200410, 'Ile-de-France', 'FR'),
          ];
      final cities = await repository.search('Paris');
      expect(cities.map((c) => c.region), ['Ile-de-France, FR', 'Texas, US']);
    });

    test('text the API rejects has no results', () async {
      fake.direct = (_) => http.Response('{}', 400);
      expect(await repository.search(','), isEmpty);
    });

    test('being offline is an error, not an empty result', () async {
      fake.offline = true;
      await expectLater(
        repository.search('Paris'),
        throwsA(isA<WeatherException>()),
      );
    });
  });

  test('city weather uses the light endpoint', () async {
    const city = City(name: 'Paris', lat: 48.8, lon: 2.3);
    final weather = await repository.cityWeather(city);
    expect(weather.temp, 18.2);
    expect(weather.sky.description, 'Light rain');
    expect(fake.paths, ['/data/2.5/weather']);
  });
}
