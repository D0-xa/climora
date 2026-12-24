import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/widgets/sun_path.dart';

const _hour = 1 / 24;

void main() {
  SunPath path({double sunrise = 0.25, double dayLength = 0.5}) => SunPath(
    size: const Size(300, 125),
    sunrise: sunrise,
    dayLength: dayLength,
  );

  test('day and night meet at the same slope', () {
    for (final (sunrise, dayLength) in [(0.25, 0.5), (0.33, 0.33), (0.2, 0.7)]) {
      final sun = path(sunrise: sunrise, dayLength: dayLength);
      double slope(double from) {
        final step = sun.at(from + 1e-5) - sun.at(from);
        return step.dy / step.dx;
      }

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
    for (final dayLength in [0.01, 0.2, 0.5, 0.74]) {
      final sun = path(dayLength: dayLength);
      expect(sun.x(1) - sun.x(0), closeTo(280, 0.01));
      for (var time = 0.0; time <= 1; time += 0.01) {
        expect(sun.at(time).dy, inInclusiveRange(0, 125));
      }
    }
  });

  test('moves steadily right where the sun sets after midnight', () {
    final sun = path(sunrise: 0.2, dayLength: 0.85);
    expect(sun.x(0), closeTo(10, 0.01));
    expect(sun.x(1), closeTo(290, 0.01));
    for (var time = 0.0; time < 0.99; time += 0.01) {
      expect(sun.x(time + 0.01), greaterThan(sun.x(time)));
    }
  });

  test('the moon is out from 2 h after sunset to 1 h before sunrise', () {
    final sun = path();
    expect(sun.moonAt(0.5), 0);
    expect(sun.moonAt(0.75 + 1.9 * _hour), 0);
    expect(sun.moonAt(0.75 + 2.1 * _hour), 1);
    expect(sun.moonAt(0), 1);
    expect(sun.moonAt(0.25 - 1.1 * _hour), 1);
    expect(sun.moonAt(0.25 - 0.9 * _hour), 0);
  });

  test('the moon still appears on a night shorter than 3 hours', () {
    final sun = path(sunrise: 1 * _hour, dayLength: 22 * _hour);
    expect(sun.moonAt(0.2 * _hour), 1);
    expect(sun.moonAt(23.1 * _hour), 0);
  });
}
