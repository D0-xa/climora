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
        .having((e) => '$e', 'text', isNot(contains('secret-key'))),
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
      await expectLater(fake.api.oneCall(1, 2), failsWith(failure));
    });
  });

  test('no connection is offline, without leaking the key', () async {
    final fake = FakeOpenWeather()..offline = true;
    await expectLater(
      fake.api.oneCall(1, 2),
      failsWith(WeatherFailure.offline),
    );
  });

  test('a stalled request times out', () async {
    final api = OpenWeatherApi(
      apiKey: 'secret-key',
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

  test('leaves nothing out of One Call', () async {
    final fake = FakeOpenWeather();
    await fake.api.oneCall(1, 2);
    expect(fake.requests.single.queryParameters, isNot(contains('exclude')));
  });

  test('always asks for metric units', () async {
    final fake = FakeOpenWeather();
    await fake.api.oneCall(1, 2);
    await fake.api.hourly(1, 2);
    await fake.api.current(1, 2);
    expect(
      fake.requests.map((uri) => uri.queryParameters['units']),
      everyElement('metric'),
    );
  });

  test('search text with special characters reaches the API intact', () async {
    final fake = FakeOpenWeather();
    await fake.api.placesNamed('Trinidad & Tobago #1');
    expect(fake.requests.single.queryParameters['q'], 'Trinidad & Tobago #1');
  });
}
