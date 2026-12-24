import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The path of the sun over one day, from midnight to midnight.
///
/// Times are fractions of a day, where 0 is midnight and 0.5 is noon.
@immutable
class SunPath {
  const SunPath({
    required this.size,
    required this.sunrise,
    required this.dayLength,
  });

  final Size size;
  final double sunrise;
  final double dayLength;

  double get bodyRadius => (size.height * 0.11).clamp(6.5, 10);

  double get horizon => size.height * 0.66;

  double get _nightLength => 1 - dayLength;

  double x(double time) =>
      bodyRadius + time * (size.width - 2 * bodyRadius);

  Offset at(double time) {
    final dayReach = horizon - bodyRadius * 1.3;
    final nightReach = size.height - horizon - bodyRadius * 1.1;
    final sinceSunrise = (time - sunrise) % 1;

    if (sinceSunrise <= dayLength) {
      final rise = math.sin(math.pi * sinceSunrise / dayLength);
      return Offset(x(time), horizon - dayReach * rise);
    }
    // Leaves the horizon at the slope the day curve arrives with, so the two
    // join smoothly, then levels off because there is less room below.
    final steepness =
        dayReach * math.pi * _nightLength / (dayLength * nightReach);
    final night = (sinceSunrise - dayLength) / _nightLength;
    return Offset(
      x(time),
      horizon +
          nightReach * _tanh(steepness * math.sin(math.pi * night) / math.pi),
    );
  }

  static double _tanh(double x) {
    final e = math.exp(-2 * x);
    return (1 - e) / (1 + e);
  }

  /// How far the sun has given way to the moon, from 0 to 1.
  ///
  /// It is still light for a while after sunset and before sunrise, so they
  /// swap 30 minutes from either, or sooner when the night is short. The swap
  /// is brief, so that the app rarely opens on something in between.
  double moonAt(double time) {
    final sinceSunrise = (time - sunrise) % 1;
    if (sinceSunrise <= dayLength) return 0;

    const minute = 1 / (24 * 60);
    final fromSun = math.min(sinceSunrise - dayLength, 1 - sinceSunrise);
    final swap = math.min(30 * minute, _nightLength / 3);
    return ((fromSun - swap) / (4 * minute) + 0.5).clamp(0, 1);
  }
}

/// Draws a [SunPath], filled up to [now], with the sun or moon at that point.
class SunPathPainter extends CustomPainter {
  const SunPathPainter({
    required this.sunrise,
    required this.dayLength,
    required this.now,
    required this.dayColor,
    required this.nightColor,
    required this.lineColor,
    required this.moonColor,
    required this.background,
  });

  final double sunrise;
  final double dayLength;
  final double now;
  final Color dayColor;
  final Color nightColor;
  final Color lineColor;
  final Color moonColor;

  /// What the card is painted in. Keeps the moon clear of the line behind it.
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final sun = SunPath(size: size, sunrise: sunrise, dayLength: dayLength);
    final horizon = sun.horizon;
    final left = sun.x(0);
    final right = sun.x(1);

    const steps = 180;
    final path = Path()..moveTo(left, sun.at(0).dy);
    for (var i = 1; i <= steps; i++) {
      final point = sun.at(i / steps);
      path.lineTo(point.dx, point.dy);
    }
    final area =
        Path.from(path)
          ..lineTo(right, horizon)
          ..lineTo(left, horizon)
          ..close();

    final body = sun.at(now);
    canvas
      ..save()
      ..clipPath(area)
      ..drawRect(
        Rect.fromLTRB(left, 0, body.dx, horizon),
        Paint()..color = dayColor,
      )
      ..drawRect(
        Rect.fromLTRB(left, horizon, body.dx, size.height),
        Paint()..color = nightColor,
      )
      ..restore();

    final line =
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(path, line)
      ..drawLine(Offset(left, horizon), Offset(right, horizon), line);

    final moon = sun.moonAt(now);
    if (moon < 1) _paintSun(canvas, body, sun.bodyRadius, 1 - moon);
    if (moon > 0) _paintMoon(canvas, body, sun.bodyRadius, moon);
  }

  static void _paintSun(
    Canvas canvas,
    Offset center,
    double radius,
    double opacity,
  ) {
    const core = Color(0xffffc21a);
    const edge = Color(0xfff98a0c);
    final disc = Rect.fromCircle(center: center, radius: radius * 0.62);
    final rays =
        Paint()
          ..color = edge.withValues(alpha: opacity)
          ..strokeWidth = radius * 0.2
          ..strokeCap = StrokeCap.round;

    canvas.drawCircle(
      center,
      radius * 1.45,
      Paint()..color = core.withValues(alpha: 0.28 * opacity),
    );
    for (var i = 0; i < 8; i++) {
      final direction = Offset.fromDirection(i * math.pi / 4);
      canvas.drawLine(
        center + direction * radius * 0.88,
        center + direction * radius * 1.15,
        rays,
      );
    }
    canvas.drawOval(
      disc,
      Paint()
        ..shader = RadialGradient(
          colors: [
            core.withValues(alpha: opacity),
            edge.withValues(alpha: opacity),
          ],
          stops: const [0.35, 1],
        ).createShader(disc),
    );
  }

  void _paintMoon(
    Canvas canvas,
    Offset center,
    double radius,
    double opacity,
  ) {
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: radius * 0.92)),
      Path()..addOval(
        Rect.fromCircle(
          center: center + Offset(radius * 0.42, -radius * 0.26),
          radius: radius * 0.76,
        ),
      ),
    );
    canvas
      ..drawCircle(
        center,
        radius * 1.2,
        Paint()..color = background.withValues(alpha: opacity),
      )
      ..drawPath(
        crescent,
        Paint()..color = moonColor.withValues(alpha: opacity),
      );
  }

  @override
  bool shouldRepaint(SunPathPainter old) =>
      sunrise != old.sunrise ||
      dayLength != old.dayLength ||
      now != old.now ||
      dayColor != old.dayColor ||
      nightColor != old.nightColor ||
      lineColor != old.lineColor ||
      moonColor != old.moonColor ||
      background != old.background;
}
