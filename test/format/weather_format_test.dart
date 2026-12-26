import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/units.dart';

void main() {
  final texts = lookupAppText(const Locale('en'));

  test('age', () {
    String age(int minutes) => texts.age(Duration(minutes: minutes));
    expect(age(-5), 'Now');
    expect(age(9), 'Now');
    expect(age(12), 'Updated 12 min ago');
    expect(age(59), 'Updated 59 min ago');
    expect(age(60), 'Updated 1 h ago');
    expect(age(47 * 60), 'Updated 47 h ago');
    expect(age(48 * 60), 'Updated 2 days ago');
  });

  final metric = WeatherFormat(Units.metric);
  final imperial = WeatherFormat(Units.imperial);

  test('temperature', () {
    expect(metric.temperature(21.4), '21°');
    expect(metric.temperature(21.5), '22°');
    expect(metric.temperature(-3.6), '-4°');
    expect(metric.temperature(-0.3), '0°');
    expect(imperial.temperature(0), '32°');
    expect(imperial.temperature(21.5), '71°');
    expect(imperial.temperature(-40), '-40°');
  });

  test('wind speed', () {
    expect(metric.windSpeed(10), '36');
    expect(imperial.windSpeed(10), '22');
    String inUnit(WindUnit unit) =>
        WeatherFormat(Units(wind: unit)).windSpeed(10);
    expect(inUnit(WindUnit.metresPerSecond), '10');
    expect(inUnit(WindUnit.knots), '19');
  });

  test('pressure', () {
    expect(metric.pressure(1013), '1,013');
    expect(metric.pressure(998), '998');
    expect(imperial.pressure(1013), '29.91');
    final mmHg = WeatherFormat(const Units(pressure: PressureUnit.mmHg));
    expect(mmHg.pressure(1013.25), '760');
  });

  test('precipitation', () {
    expect(metric.precipitation(0), '0.0');
    expect(metric.precipitation(2.54), '2.5');
    expect(imperial.precipitation(0), '0.00');
    expect(imperial.precipitation(25.4), '1.00');
  });

  test('hourly precipitation is in the chosen unit and shows a trace', () {
    expect(metric.hourlyPrecipitation(0.1), '<0.25');
    expect(metric.hourlyPrecipitation(2.54), '2.5');
    expect(imperial.hourlyPrecipitation(0.1), '<0.01');
    expect(imperial.hourlyPrecipitation(2.54), '0.10');
  });

  test('chance of rain rounds down to the nearest ten percent', () {
    expect(metric.chance(0), '0%');
    expect(metric.chance(0.09), '0%');
    expect(metric.chance(0.47), '40%');
    for (var i = 0; i <= 10; i++) {
      expect(metric.chance(i / 10), '${i * 10}%');
    }
  });

  test('wind description uses km/h thresholds', () {
    expect(
      [1, 5, 10, 15, 20, 30].map((v) => texts.windStrength(v.toDouble())),
      ['Calm', 'Light', 'Moderate', 'Strong', 'Storm', 'Severe'],
    );
  });

  test('days and hours', () {
    final now = DateTime.utc(2026, 12, 24, 14, 20);
    final later = DateTime.utc(2026, 12, 30, 14);
    expect(metric.day(now, DayStyle.long, now: now), 'Today');
    expect(metric.day(later, DayStyle.weekday, now: now), 'Wed');
    expect(metric.day(later, DayStyle.short, now: now), 'Wed 30 Dec');
    expect(metric.day(later, DayStyle.medium, now: now), 'Wednesday 30 Dec');
    expect(metric.hour(DateTime.utc(2026, 12, 24, 14), now: now), 'Now');
    expect(metric.hour(later, now: now), '14:00');
  });

  test('moments name the day unless it is today', () {
    final now = DateTime.utc(2026, 12, 24, 14, 20);
    String moment(int day, int hour) =>
        metric.moment(DateTime.utc(2026, 12, day, hour), now: now);
    expect(moment(24, 18), '18:00');
    expect(moment(25, 0), 'Fri 00:00');
    expect(moment(30, 14), 'Wed 14:00');
    // Another Thursday.
    expect(moment(31, 9), 'Thu 31 Dec 09:00');
    expect(moment(17, 9), 'Thu 17 Dec 09:00');
  });

  test('12-hour time', () {
    final format = WeatherFormat(Units.metric, twentyFourHour: false);
    final now = DateTime.utc(2026, 12, 24, 14, 20);
    DateTime at(int hour, [int minute = 0]) =>
        DateTime.utc(2026, 12, 25, hour, minute);
    expect(format.time(at(0, 5)), '12:05 AM');
    expect(format.time(at(17, 5)), '5:05 PM');
    expect(format.hour(at(12), now: now), '12 PM');
    expect(format.hour(at(0), now: now), '12 AM');
    // As in India, where hours in the forecast start at half past.
    expect(format.hour(at(9, 30), now: now), '9:30 AM');
    expect(format.hour(DateTime.utc(2026, 12, 24, 14), now: now), 'Now');
  });
}
