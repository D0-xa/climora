import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:climora/data/open_weather_api.dart';
import 'package:climora/data/weather_exception.dart';

import '../support/fake_weather.dart';

void main() {
  Matcher failsWith(WeatherFailure failure) => throwsA(
    isA<WeatherException>()
        .having((e) => e.failure, 'failure', failure)
        .having((e) => '$e', 'text', isNot(contains('51.5'))),
  );

  const statuses = {
    401: WeatherFailure.badKey,
    404: WeatherFailure.badRequest,
    429: WeatherFailure.rateLimited,
    500: WeatherFailure.server,
  };
  statuses.forEach((status, failure) {
    test('status $status is ${failure.name}', () async {
      final fake = FakeOpenWeather()..oneCall = (_) => http.Response('{}', status);
      await expectLater(fake.api.oneCall(51.5, 2), failsWith(failure));
    });
  });

  test('no connection is offline, without giving away the place', () async {
    final fake = FakeOpenWeather()..offline = true;
    await expectLater(
      fake.api.oneCall(51.5, 2),
      failsWith(WeatherFailure.offline),
    );
  });

  test('a stalled request times out', () async {
    final api = OpenWeatherApi(
      proxy: Uri.parse('https://proxy.example'),
      client: MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(api.oneCall(1, 2), failsWith(WeatherFailure.timeout));
  });

  test('a page that is not JSON is bad data', () async {
    final fake =
        FakeOpenWeather()..oneCall = (_) => http.Response('<html>', 200);
    await expectLater(
      fake.api.oneCall(1, 2),
      failsWith(WeatherFailure.badData),
    );
  });

  // The proxy refuses anything else, and adds the units and the key itself.
  test('asks the proxy for a place, and nothing more', () async {
    final fake = FakeOpenWeather();
    final api = fake.api;
    await api.oneCall(1, -2.5);
    await api.hourly(1, -2.5);
    await api.air(1, -2.5);
    await api.current(1, -2.5);
    await api.placesAt(1, -2.5);
    expect(fake.requests.map((uri) => '$uri'), [
      for (final path in [
        'data/3.0/onecall',
        'data/2.5/forecast/hourly',
        'data/2.5/air_pollution/forecast',
        'data/2.5/weather',
        'geo/1.0/reverse',
      ])
        'https://proxy.example/$path?lat=1.0&lon=-2.5',
    ]);
  });

  test('search text with special characters reaches the API intact', () async {
    final fake = FakeOpenWeather();
    await fake.api.placesNamed('Trinidad & Tobago #1');
    expect(fake.requests.single.queryParameters['q'], 'Trinidad & Tobago #1');
  });
}
