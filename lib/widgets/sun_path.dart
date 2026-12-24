import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The path of the sun over one day, from midnight to midnight.
///
/// It is one smooth wave: a tall arc for the day, and a shallower one for the
/// night. The day gets more of the width than its share of the hours, because
/// the night arcs would otherwise have to bend sharply to fit.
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

  double get horizon => size.height * 0.6;

  double get _nightLength => 1 - dayLength;

  double get _dayReach => horizon - bodyRadius * 1.3;

  /// The day's share of the width. Never so little that a night arc of
  /// matching slope would be too deep to fit below the horizon.
  double get _dayShare => 0.61 + 0.39 * math.pow(dayLength, 3);

  /// Arcs meet at the same slope when their heights match their widths.
  double get _nightReach => _dayReach * (1 - _dayShare) / _dayShare;

  double x(double time) {
    final sunset = sunrise + dayLength;
    // Where the sun sets after midnight, the end of the day before counts too.
    final daylight =
        (math.min(time, sunset) - sunrise).clamp(0.0, dayLength) +
        math.min(time, math.max(0.0, sunset - 1));
    final share =
        daylight / dayLength * _dayShare +
        (time - daylight) / _nightLength * (1 - _dayShare);
    return bodyRadius + share * (size.width - 2 * bodyRadius);
  }

  Offset at(double time) {
    final sinceSunrise = (time - sunrise) % 1;
    final height =
        sinceSunrise <= dayLength
            ? _dayReach * math.sin(math.pi * sinceSunrise / dayLength)
            : -_nightReach *
                math.sin(math.pi * (sinceSunrise - dayLength) / _nightLength);
    return Offset(x(time), horizon - height);
  }

  /// How far the sun has given way to the moon, from 0 to 1.
  ///
  /// The moon is out from 2 hours after sunset until 1 hour before sunrise.
  /// Short nights scale that down, so that it always gets a third of the night.
  /// The swap is brief, so that the app rarely opens on something in between.
  double moonAt(double time) {
    final sinceSunset = (time - sunrise) % 1 - dayLength;
    if (sinceSunset <= 0) return 0;

    const hour = 1 / 24;
    final scale = math.min(1, _nightLength * 2 / 3 / (3 * hour));
    final afterStart = sinceSunset - 2 * hour * scale;
    final beforeEnd = _nightLength - hour * scale - sinceSunset;
    const swap = hour / 15;
    return (math.min(afterStart, beforeEnd) / swap + 0.5).clamp(0, 1);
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

    for (var i = 0; i < 8; i++) {
      final direction = Offset.fromDirection(i * math.pi / 4);
      canvas.drawLine(
        center + direction * radius * 0.88,
        center + direction * radius * 1.015,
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
