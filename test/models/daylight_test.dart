import 'package:flutter_test/flutter_test.dart';

import 'package:climora/data/open_weather_api.dart';
import 'package:climora/data/weather_parser.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import '../support/fake_weather.dart';

void main() {
  Forecast forecast(Json oneCall, {double lat = 51.5}) => parseForecast(
    city: City(name: 'Somewhere', lat: lat, lon: 0),
    oneCall: oneCall,
    hourly: null,
    air: null,
    fetchedAt: testNow,
  );

  test('the last sunrise or sunset decides, also on later days', () {
    final london = forecast(oneCallJson());
    for (final (day, hour, minute, isNight) in [
      (24, 0, 30, true),
      (24, 7, 59, true),
      (24, 8, 0, false),
      (24, 15, 59, false),
      (24, 16, 0, true),
      (25, 3, 0, true),
      (25, 12, 0, false),
      (28, 20, 0, true),
    ]) {
      expect(
        london.isNightAt(DateTime.utc(2026, 12, day, hour, minute)),
        isNight,
        reason: '$day Dec, $hour:$minute',
      );
    }
  });

  test('the sun can set after midnight', () {
    // Up from 03:00 until 00:30, as in Reykjavik in June.
    final json = oneCallJson();
    for (final (i, day) in (json['daily'] as List<Json>).indexed) {
      day['sunrise'] = unix(DateTime.utc(2026, 12, 24 + i, 3));
      day['sunset'] = unix(DateTime.utc(2026, 12, 25 + i, 0, 30));
    }
    final place = forecast(json);
    expect(place.isNightAt(DateTime.utc(2026, 12, 24, 23, 50)), isFalse);
    expect(place.isNightAt(DateTime.utc(2026, 12, 25, 0, 20)), isFalse);
    expect(place.isNightAt(DateTime.utc(2026, 12, 25, 0, 40)), isTrue);
    expect(place.isNightAt(DateTime.utc(2026, 12, 25, 3)), isFalse);
  });

  test('near the poles the season decides, not the icon', () {
    // Sent for McMurdo and Tromsø on 2026-12-26.
    for (final (lat, icon, month, isNight) in [
      (-77.9, '01n', 12, false),
      (69.7, '01d', 12, true),
      (-77.9, '01d', 6, true),
      (69.7, '01n', 6, false),
    ]) {
      final place = forecast(
        oneCallJson(
          current: {'weather': sky(800, icon)},
          day: {'sunrise': 0, 'sunset': 0},
        ),
        lat: lat,
      );
      expect(
        place.isNightAt(DateTime.utc(2026, month, 24, 12)),
        isNight,
        reason: '$lat in month $month',
      );
    }
  });

  test('the moon phase comes from the day', () {
    expect(
      forecast(
        oneCallJson(day: {'moon_phase': 0.59}),
      ).current.conditions.moonPhase,
      0.59,
    );
    expect(forecast(oneCallJson()).current.conditions.moonPhase, isNull);
  });
}
