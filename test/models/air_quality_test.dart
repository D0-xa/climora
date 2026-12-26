import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/data/air_parser.dart';
import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/models/place_clock.dart';
import 'package:climora/models/units.dart';
import 'package:climora/widgets/air_wheel.dart';

import '../support/fake_weather.dart';

void main() {
  final texts = lookupAppText(const Locale('en'));
  final format = WeatherFormat(Units.metric);
  const clock = PlaceClock.fixed(Duration(hours: 1));

  test('levels start at the limits OpenWeather gives', () {
    expect(
      [
        0.0,
        9.9,
        10.0,
        25.0,
        50.0,
        74.9,
        75.0,
        900.0,
      ].map(Pollutant.fineDust.levelOf),
      [
        AirLevel.good,
        AirLevel.good,
        AirLevel.fair,
        AirLevel.moderate,
        AirLevel.poor,
        AirLevel.poor,
        AirLevel.veryPoor,
        AirLevel.veryPoor,
      ],
    );
  });

  test('reads real answers, and finds what is behind the level', () {
    for (final (place, level, amounts, cause) in [
      ('Abuja', 4, [55.01, 97.02, 44.22, 3.97, 1, 581.5], 'fine dust'),
      // Both dusts are past the last limit, so how far past decides.
      ('Kano', 5, [110.75, 299.55, 68.22, 5.01, 2.18, 453.68], 'dust'),
      ('Cairo', 4, [44.28, 126.12, 75.97, 2.15, 0.7, 157.79], 'dust'),
      ('London', 2, [2.25, 5, 71.84, 7.55, 3.4, 129.05], 'ozone'),
      ('Port Harcourt', 1, [2.38, 4.84, 28.12, 0.1, 0.06, 137.98], null),
    ]) {
      final air =
          parseAir(airJson(level: level, amounts: amounts), clock).first;
      expect(air.level.number, level, reason: place);
      expect(
        texts.airCause(air),
        cause == null ? null : 'Mostly $cause',
        reason: place,
      );
      // Its own limits agree with OpenWeather.
      expect(
        air.worstFirst
            .map((p) => p.levelOf(air.amounts[p]!).number)
            .reduce((a, b) => a > b ? a : b),
        level,
        reason: place,
      );
    }
  });

  test('hours are local to the place', () {
    final air = parseAir(airJson(), clock);
    expect(air, hasLength(96));
    expect(air.first.time, DateTime.utc(2026, 12, 24, 15));
  });

  test('what cannot be read is skipped', () {
    expect(parseAir(null, clock), isEmpty);
    expect(parseAir({'list': 'none'}, clock), isEmpty);
    final air = parseAir({
      'list': [
        'nonsense',
        {'dt': 5},
        for (final number in [0, 6, 'bad', 3])
          {
            'dt': unix(testNow),
            'main': {'aqi': number},
            'components': {'pm10': 60, 'o3': 'much'},
          },
      ],
    }, clock);
    expect(air.single.level, AirLevel.moderate);
    expect(air.single.amounts, {Pollutant.dust: 60.0});

    const empty = AirLevel.poor;
    final bare = AirQuality(time: testNow, level: empty, amounts: const {});
    expect(texts.airCause(bare), isNull);
  });

  test('a slice is as full as its worst pollutant is through the level', () {
    // Cairo, on 2026-12-26.
    final air =
        parseAir(
          airJson(level: 3, amounts: [19.5, 78.5, 57.6, 2.15, 0.7, 157.79]),
          clock,
        ).first;
    expect(air.pollutantsAt(AirLevel.good), [
      Pollutant.ozone,
      Pollutant.nitrogenDioxide,
      Pollutant.carbonMonoxide,
      Pollutant.sulphurDioxide,
    ]);
    expect(air.progressAt(AirLevel.good), closeTo(0.96, 0.001));
    expect(air.progressAt(AirLevel.fair), closeTo(0.633, 0.001));
    expect(air.progressAt(AirLevel.moderate), closeTo(0.57, 0.001));
    expect(air.progressAt(AirLevel.poor), isNull);

    expect(
      format.airSlice(air, AirLevel.good),
      'Good, 4 pollutants, 96% of the way to fair',
    );
    expect(
      format.airSlice(air, AirLevel.fair),
      'Fair, 1 pollutant, 63% of the way to moderate',
    );
    expect(format.airSlice(air, AirLevel.poor), 'Poor, nothing in the air');
  });

  test('the last level is full at twice where it starts', () {
    const dust = Pollutant.fineDust;
    expect(dust.progressOf(75), 0);
    expect(dust.progressOf(112.5), 0.5);
    expect(dust.progressOf(150), 1);
    expect(dust.progressOf(900), 1);
    // A level that has only just begun still doesn't look empty.
    expect(sliceSize(0), greaterThan(0.3));
    expect(sliceSize(null), 0);
    expect(sliceSize(1), 1);
  });

  test('amounts have a decimal only while they are small', () {
    expect([0.0, 3.97, 55.01, 581.5].map(format.concentration), [
      '0.0 µg/m³',
      '4.0 µg/m³',
      '55 µg/m³',
      '582 µg/m³',
    ]);
  });
}
