import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A badge shape with rounded points around its edge.
class ScallopedClipper extends CustomClipper<Path> {
  ScallopedClipper({
    this.scallopCount = 6,
    this.scallopDepth = 3,
    this.capPortion =
        0.09, // 0..1 fraction of each scallop allocated to the rounded cap
    this.controlBias = 0.5, // 0..1 bias of side control angles toward the cap
  }) : assert(scallopCount >= 2);

  final int scallopCount;
  final double scallopDepth;

  /// Fraction of each scallop’s angle taken by the rounded tip (outer arc).
  /// Typical range: 0.15–0.45. Higher = broader, rounder tip.
  final double capPortion;

  /// Where to place the side bezier control angles between start/end and the cap edge.
  /// 0 = at start/end (pointier sides), 1 = at cap edge (flatter sides).
  final double controlBias;

  @override
  Path getClip(Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) / 2;

    // Keep the scallops within the canvas.
    final innerR = (maxR - scallopDepth).clamp(0.0, double.infinity);

    final path = Path();
    final step = 2 * math.pi / scallopCount;
    final outerR = innerR + scallopDepth;

    // Clamp to safe ranges.
    final safeCap = capPortion.clamp(0.0, 0.9);
    final bias = controlBias.clamp(0.0, 1.0);
    final capSweep = step * safeCap;
    final capHalf = capSweep / 2;

    Offset outerPoint(double a) =>
        Offset(c.dx + outerR * math.cos(a), c.dy + outerR * math.sin(a));
    Offset innerPoint(double a) =>
        Offset(c.dx + innerR * math.cos(a), c.dy + innerR * math.sin(a));

    double lerpAngle(double a, double b, double t) => a + (b - a) * t;

    for (int i = 0; i < scallopCount; i++) {
      final aStart = i * step;
      final aEnd = (i + 1) * step;
      final aMid = (aStart + aEnd) / 2;

      // Points on the outer circle.
      final pStart = outerPoint(aStart);
      final pEnd = outerPoint(aEnd);

      // Edges of the rounded cap around the tip.
      final aCapL = aMid - capHalf;
      final aCapR = aMid + capHalf;
      final pCapL = outerPoint(aCapL);

      // Bezier controls on the inner circle, biased toward the cap edges.
      final aCtrlL = lerpAngle(aStart, aCapL, bias);
      final aCtrlR = lerpAngle(aEnd, aCapR, bias);
      final ctrlL = innerPoint(aCtrlL);
      final ctrlR = innerPoint(aCtrlR);

      if (i == 0) {
        path.moveTo(pStart.dx, pStart.dy);
      }

      // Left side: organic inward pull toward the inner circle.
      path.quadraticBezierTo(ctrlL.dx, ctrlL.dy, pCapL.dx, pCapL.dy);

      // Rounded tip: short outer arc centered at the badge center.
      path.arcTo(
        Rect.fromCircle(center: c, radius: outerR),
        aCapL,
        capSweep,
        false,
      );

      // Right side: organic return toward the next outer point.
      path.quadraticBezierTo(ctrlR.dx, ctrlR.dy, pEnd.dx, pEnd.dy);
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant ScallopedClipper old) =>
      scallopCount != old.scallopCount ||
      scallopDepth != old.scallopDepth ||
      capPortion != old.capPortion ||
      controlBias != old.controlBias;
}

/// A gauge with a needle, filled up to [level].
class DialPainter extends CustomPainter {
  const DialPainter({
    required this.level,
    required this.needleColor,
    required this.trackColor,
    required this.fillColor,
  });

  static const _start = math.pi * 0.72;
  static const _sweep = math.pi * 1.56;

  /// From 0 to 1.
  final double level;
  final Color needleColor;
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;
    final arc = Rect.fromCircle(center: center, radius: radius);
    final line =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round;

    canvas
      ..drawArc(arc, _start, _sweep, false, line..color = trackColor)
      ..drawArc(arc, _start, _sweep * level, false, line..color = fillColor)
      ..drawLine(
        center,
        center + Offset.fromDirection(_start + _sweep * level, radius * 0.68),
        Paint()
          ..color = needleColor
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(center, 4, Paint()..color = needleColor);
  }

  @override
  bool shouldRepaint(DialPainter old) =>
      level != old.level ||
      needleColor != old.needleColor ||
      trackColor != old.trackColor ||
      fillColor != old.fillColor;
}

/// The sun's path over a day, above the horizon between sunrise and sunset.
class SunPathPainter extends CustomPainter {
  const SunPathPainter({
    required this.sunrise,
    required this.dayLength,
    required this.now,
    required this.dayColor,
    required this.nightColor,
    required this.lineColor,
    required this.sunColor,
  });

  /// Times are fractions of a day, where 0 is midnight and 0.5 is noon.
  final double sunrise;
  final double dayLength;

  /// Null to show the whole day without a sun, for days other than today.
  final double? now;
  final Color dayColor;
  final Color nightColor;
  final Color lineColor;
  final Color sunColor;

  /// From 1 at the sun's highest to -1 at its lowest.
  double _height(double time) {
    final sinceSunrise = (time - sunrise) % 1;
    return sinceSunrise <= dayLength
        ? math.sin(math.pi * sinceSunrise / dayLength)
        : -math.sin(
          math.pi * (sinceSunrise - dayLength) / (1 - dayLength),
        );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 6.0;
    final horizon = size.height * 0.68;
    Offset at(double time) {
      final height = _height(time);
      final reach = height > 0 ? horizon - inset : size.height - horizon - inset;
      return Offset(time * size.width, horizon - height * reach);
    }

    const steps = 96;
    final path = Path()..moveTo(0, at(0).dy);
    for (var i = 1; i <= steps; i++) {
      final point = at(i / steps);
      path.lineTo(point.dx, point.dy);
    }
    final area =
        Path.from(path)
          ..lineTo(size.width, horizon)
          ..lineTo(0, horizon)
          ..close();

    final elapsed = (now ?? 1) * size.width;
    canvas
      ..save()
      ..clipPath(area)
      ..drawRect(
        Rect.fromLTRB(0, 0, elapsed, horizon),
        Paint()..color = dayColor,
      )
      ..drawRect(
        Rect.fromLTRB(0, horizon, elapsed, size.height),
        Paint()..color = nightColor,
      )
      ..restore();

    final line =
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(path, line)
      ..drawLine(Offset(0, horizon), Offset(size.width, horizon), line);

    if (now case final now?) {
      canvas.drawCircle(at(now), 5, Paint()..color = sunColor);
    }
  }

  @override
  bool shouldRepaint(SunPathPainter old) =>
      sunrise != old.sunrise ||
      dayLength != old.dayLength ||
      now != old.now ||
      dayColor != old.dayColor ||
      nightColor != old.nightColor ||
      lineColor != old.lineColor ||
      sunColor != old.sunColor;
}
