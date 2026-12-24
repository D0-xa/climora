import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/widgets/sun_path.dart';

const _minute = 1 / (24 * 60);

void main() {
  SunPath path({double sunrise = 0.25, double dayLength = 0.5}) => SunPath(
    size: const Size(300, 115),
    sunrise: sunrise,
    dayLength: dayLength,
  );

  test('day and night meet at the same slope', () {
    for (final (sunrise, dayLength) in [(0.25, 0.5), (0.33, 0.33), (0.2, 0.7)]) {
      final sun = path(sunrise: sunrise, dayLength: dayLength);
      double slope(double from) =>
          (sun.at(from + 1e-5).dy - sun.at(from).dy) / 1e-5;

      for (final join in [sunrise, sunrise + dayLength]) {
        expect(sun.at(join).dy, closeTo(sun.horizon, 0.01));
        expect(
          slope(join - 2e-5) / slope(join + 1e-5),
          closeTo(1, 0.01),
          reason: 'sunrise $sunrise, day $dayLength',
        );
      }
    }
  });

  test('stays within its bounds', () {
    for (final dayLength in [0.01, 0.2, 0.5, 0.8, 0.99]) {
      final sun = path(dayLength: dayLength);
      for (var time = 0.0; time <= 1; time += 0.01) {
        expect(sun.at(time).dy, inInclusiveRange(0, 115));
      }
    }
  });

  test('the moon takes over 30 minutes from sunset and sunrise', () {
    final sun = path();
    expect(sun.moonAt(0.5), 0);
    expect(sun.moonAt(0.75 + 27 * _minute), 0);
    expect(sun.moonAt(0.75 + 30 * _minute), closeTo(0.5, 0.01));
    expect(sun.moonAt(0.75 + 33 * _minute), 1);
    expect(sun.moonAt(0), 1);
    expect(sun.moonAt(0.25 - 33 * _minute), 1);
    expect(sun.moonAt(0.25 - 27 * _minute), 0);
  });
}
