import 'dart:ui';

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
    for (final (sunrise, dayLength) in [
      (0.25, 0.5),
      (0.33, 0.33),
      (0.2, 0.7),
    ]) {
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

  group('the colours dissolve', () {
    const size = Size(300, 125);
    const red = Color(0xffff0000);
    const clear = Color(0x00000000);

    /// How solid the fill is beside the horizon, at each of [times].
    Future<List<double>> solidity(
      WidgetTester tester,
      List<double> times, {
      required double now,
      double tint = 0,
    }) async {
      final recorder = PictureRecorder();
      SunPathPainter(
        sunrise: 0.25,
        dayLength: 0.5,
        now: now,
        tint: tint,
        noonColor: red,
        horizonColor: red,
        duskColor: red,
        nightColor: red,
        lineColor: clear,
        moonColor: clear,
        background: clear,
      ).paint(Canvas(recorder), size);
      final picture = recorder.endRecording();
      final data = await tester.runAsync(() async {
        final image = await picture.toImage(300, 125);
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!;
      });
      picture.dispose();

      final sun = path();
      return [
        for (final time in times)
          () {
            final y = (sun.horizon + sun.heightAt(time).sign * -3).round();
            final offset = (y * 300 + sun.x(time).round()) * 4;
            return data!.getUint8(offset + 3) / 255;
          }(),
      ];
    }

    testWidgets('at the left edge and around the sun', (tester) async {
      final [start, morning, before, after, evening] = await solidity(tester, [
        0.01,
        0.35,
        0.56,
        0.64,
        0.72,
      ], now: 0.6);
      expect(start, lessThan(0.1));
      expect(morning, 1);
      expect(before, inExclusiveRange(0.5, 1));
      expect(after, inExclusiveRange(0, 0.5));
      expect(evening, 0);
    });

    testWidgets('at both edges on other days', (tester) async {
      final [start, noon, end] = await solidity(
        tester,
        [0.01, 0.5, 0.99],
        now: 0,
        tint: 0.4,
      );
      expect(start, lessThan(0.05));
      expect(noon, closeTo(0.4, 0.01));
      expect(end, lessThan(0.05));
    });
  });
}
