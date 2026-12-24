import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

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

  static const aspectRatio = 2.4;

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

  /// From 1 when the sun is highest, through 0 on the horizon, to -1.
  double heightAt(double time) {
    final sinceSunrise = (time - sunrise) % 1;
    return sinceSunrise <= dayLength
        ? math.sin(math.pi * sinceSunrise / dayLength)
        : -math.sin(math.pi * (sinceSunrise - dayLength) / _nightLength);
  }

  Offset at(double time) {
    final height = heightAt(time);
    final reach = height > 0 ? _dayReach : _nightReach;
    return Offset(x(time), horizon - height * reach);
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
///
/// The rest can be tinted too, for days that have no "so far". The colours
/// dissolve at both ends, like mist.
class SunPathPainter extends CustomPainter {
  const SunPathPainter({
    required this.sunrise,
    required this.dayLength,
    required this.now,
    required this.tint,
    required this.noonColor,
    required this.horizonColor,
    required this.duskColor,
    required this.nightColor,
    required this.lineColor,
    required this.moonColor,
    required this.background,
  });

  final double sunrise;
  final double dayLength;
  final double now;

  /// How strongly to colour what is after [now], from 0 to 1.
  final double tint;
  final Color noonColor;
  final Color horizonColor;
  final Color duskColor;
  final Color nightColor;
  final Color lineColor;
  final Color moonColor;

  /// What the card is painted in. Keeps the sun clear of the fill behind it.
  final Color background;

  /// Follows the height of the sun, so day and night meet in one colour.
  Color _colorAt(double height) {
    if (height > 0) {
      // The sun stays high for hours, so without this the colour would level
      // off long before noon.
      final strength = math.pow(height, 1.6).toDouble();
      return Color.lerp(horizonColor, noonColor, strength)!;
    }
    // Straight from the horizon to the night would pass through grey.
    const half = 0.45;
    return height > -half
        ? Color.lerp(horizonColor, duskColor, -height / half)!
        : Color.lerp(duskColor, nightColor, (-height - half) / (1 - half))!;
  }

  /// How much of the width it takes for the colours to dissolve, at the ends of
  /// the curve and around the sun or moon.
  static const _endMist = 0.14;
  static const _mist = 0.2;

  static double _ease(double t) => Curves.easeInOut.transform(t.clamp(0, 1));

  /// How strong the colour is at [x], where 0 and 1 are the ends of the curve
  /// and the sun or moon is at [body].
  double _strengthAt(double x, double body) {
    final ends = _ease(x / _endMist) * _ease((1 - x) / _endMist);
    // Centred on the sun, but at midnight there is nothing to show yet.
    final reach = math.min(_mist, body * 2);
    final soFar = reach == 0 ? 0.0 : _ease((body - x) / reach + 0.5);
    return ends * (tint + (1 - tint) * soFar);
  }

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
    const shades = 96;
    double across(double x) => (x - left) / (right - left);
    final stops = [for (var i = 0; i <= shades; i++) across(sun.x(i / shades))];
    final gradient = LinearGradient(
      colors: [
        for (final (i, stop) in stops.indexed)
          _colorAt(
            sun.heightAt(i / shades),
          ).withValues(alpha: _strengthAt(stop, across(body.dx))),
      ],
      stops: stops,
    );
    canvas.drawPath(
      area,
      Paint()
        ..shader = gradient.createShader(
          Rect.fromLTRB(left, 0, right, size.height),
        ),
    );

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

  void _paintSun(Canvas canvas, Offset center, double radius, double opacity) {
    const core = Color(0xffffc21a);
    const edge = Color(0xfff98a0c);
    final disc = Rect.fromCircle(center: center, radius: radius * 0.62);
    // The noon colour is close to the sun's own.
    canvas.drawCircle(
      center,
      radius * 1.2,
      Paint()..color = background.withValues(alpha: opacity),
    );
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

  void _paintMoon(Canvas canvas, Offset center, double radius, double opacity) {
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
    canvas.drawPath(
      crescent,
      Paint()..color = moonColor.withValues(alpha: opacity),
    );
  }

  @override
  bool shouldRepaint(SunPathPainter old) =>
      sunrise != old.sunrise ||
      dayLength != old.dayLength ||
      now != old.now ||
      tint != old.tint ||
      noonColor != old.noonColor ||
      horizonColor != old.horizonColor ||
      duskColor != old.duskColor ||
      nightColor != old.nightColor ||
      lineColor != old.lineColor ||
      moonColor != old.moonColor ||
      background != old.background;
}

/// The sunrise and sunset times below a [SunPath] of the same width.
///
/// Each sits under the point where the sun crosses the horizon. On a small card
/// that is too close to the edge to notice, so there they line up with the
/// edges instead.
class SunTimes extends StatelessWidget {
  const SunTimes({
    required this.sunrise,
    required this.sunset,
    required this.riseAt,
    required this.dayLength,
    super.key,
  });

  final String sunrise;
  final String sunset;

  /// As in [SunPath].
  final double riseAt;
  final double dayLength;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final label = base.copyWith(fontSize: 12, color: context.colors.muted);
    final time = base.copyWith(fontSize: 20);
    final scaler = MediaQuery.textScalerOf(context);

    Widget text(Object id, String text, TextStyle style) => LayoutId(
      id: id,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, style: style, maxLines: 1),
      ),
    );

    return CustomMultiChildLayout(
      delegate: _SunTimesLayout(
        riseAt: riseAt,
        dayLength: dayLength,
        labelHeight: _heightOf(label, scaler),
        timeHeight: _heightOf(time, scaler),
      ),
      children: [
        text(_SunText.sunriseLabel, 'Sunrise', label),
        text(_SunText.sunriseTime, sunrise, time),
        text(_SunText.sunsetLabel, 'Sunset', label),
        text(_SunText.sunsetTime, sunset, time),
      ],
    );
  }

  static double _heightOf(TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }
}

enum _SunText { sunriseLabel, sunriseTime, sunsetLabel, sunsetTime }

/// A delegate rather than a `LayoutBuilder`, which can't be used in a
/// `CardGrid`.
class _SunTimesLayout extends MultiChildLayoutDelegate {
  _SunTimesLayout({
    required this.riseAt,
    required this.dayLength,
    required this.labelHeight,
    required this.timeHeight,
  });

  /// The narrowest width at which the crossings are clearly off the edges.
  static const _minWidth = 220.0;
  static const _gap = 12.0;

  final double riseAt;
  final double dayLength;
  final double labelHeight;
  final double timeHeight;

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, labelHeight + timeHeight);

  @override
  void performLayout(Size size) {
    final limit = BoxConstraints(maxWidth: (size.width - _gap) / 2);
    final widths = {
      for (final id in _SunText.values)
        id:
            layoutChild(
              id,
              limit.copyWith(
                maxHeight: _isLabel(id) ? labelHeight : timeHeight,
              ),
            ).width,
    };
    final riseWidth = math.max(
      widths[_SunText.sunriseLabel]!,
      widths[_SunText.sunriseTime]!,
    );
    final setWidth = math.max(
      widths[_SunText.sunsetLabel]!,
      widths[_SunText.sunsetTime]!,
    );

    final path = SunPath(
      size: Size(size.width, size.width / SunPath.aspectRatio),
      sunrise: riseAt,
      dayLength: dayLength,
    );
    final rise = path.x(riseAt);
    // The sun may set after midnight, which is back at the left.
    final set = path.x((riseAt + dayLength) % 1);
    final underCrossings =
        size.width >= _minWidth &&
        rise - riseWidth / 2 >= 0 &&
        set + setWidth / 2 <= size.width &&
        set - setWidth / 2 - (rise + riseWidth / 2) >= _gap;

    for (final id in _SunText.values) {
      final width = widths[id]!;
      final isSunrise =
          id == _SunText.sunriseLabel || id == _SunText.sunriseTime;
      final left =
          underCrossings
              ? (isSunrise ? rise : set) - width / 2
              : isSunrise
              ? 0.0
              : size.width - width;
      positionChild(id, Offset(left, _isLabel(id) ? 0 : labelHeight));
    }
  }

  static bool _isLabel(_SunText id) =>
      id == _SunText.sunriseLabel || id == _SunText.sunsetLabel;

  @override
  bool shouldRelayout(_SunTimesLayout old) =>
      riseAt != old.riseAt ||
      dayLength != old.dayLength ||
      labelHeight != old.labelHeight ||
      timeHeight != old.timeHeight;
}
