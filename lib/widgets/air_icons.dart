import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:climora/models/air_quality.dart';

/// An icon for a level or a pollutant.
class AirIcon extends StatelessWidget {
  AirIcon.level(
    AirLevel level, {
    required this.size,
    required this.color,
    super.key,
  }) : _draw = _levelIcons[level]!;

  AirIcon.pollutant(
    Pollutant pollutant, {
    required this.size,
    required this.color,
    super.key,
  }) : _draw = _pollutantIcons[pollutant]!;

  final double size;
  final Color color;
  final _Draw _draw;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(_draw, color));
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.draw, this.color);

  final _Draw draw;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      _paint(canvas, draw, Offset.zero & size, color);

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.draw != draw || old.color != color;
}

/// For painters that show an icon among other things.
void paintLevelIcon(Canvas canvas, AirLevel level, Rect rect, Color color) =>
    _paint(canvas, _levelIcons[level]!, rect, color);

void _paint(Canvas canvas, _Draw draw, Rect rect, Color color) {
  canvas
    ..save()
    ..translate(rect.left, rect.top)
    ..scale(rect.width / 24);
  draw(_Pen(canvas, color));
  canvas.restore();
}

/// Draws an icon on a square of 24 by 24.
typedef _Draw = void Function(_Pen pen);

class _Pen {
  _Pen(this._canvas, Color color)
    : _fill = Paint()..color = color,
      _stroke =
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.9
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;

  final Canvas _canvas;
  final Paint _fill;
  final Paint _stroke;

  void line(double x1, double y1, double x2, double y2) =>
      _canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke);

  void outline(Path path) => _canvas.drawPath(path, _stroke);

  void ring(double x, double y, double radius) =>
      _canvas.drawCircle(Offset(x, y), radius, _stroke);

  void dot(double x, double y, double radius) =>
      _canvas.drawCircle(Offset(x, y), radius, _fill);

  void solid(Path path) => _canvas.drawPath(path, _fill);

  /// Part of a body, with a soft bend at its second point.
  void limb(List<Offset> points, double width) {
    final [from, bend, to] = points;
    final before = Offset.lerp(from, bend, 0.6)!;
    final after = Offset.lerp(bend, to, 0.4)!;
    _canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(before.dx, before.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, after.dx, after.dy)
        ..lineTo(to.dx, to.dy),
      Paint.from(_stroke)..strokeWidth = width,
    );
  }
}

final Map<AirLevel, _Draw> _levelIcons = {
  // A leaf.
  AirLevel.good:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(6, 18)
                ..cubicTo(2.5, 10, 9, 4, 20.5, 3.5)
                ..cubicTo(20.5, 15, 14, 21.5, 6, 18)
                ..close(),
            )
            ..line(3, 21, 13, 11),
  // Someone out for a walk.
  AirLevel.fair:
      (pen) =>
          pen
            // Slightly ahead of the body, so that it moves forward.
            ..dot(13.5, 3.3, 2)
            // The body and the leg in front are one shape, so no join shows.
            ..solid(
              Path()
                ..moveTo(10.1, 7.1)
                ..lineTo(10.97, 6.47)
                // The shoulders, lower in front.
                ..cubicTo(11.5, 6.09, 13.45, 6.35, 14.07, 7.24)
                ..lineTo(13.85, 10)
                ..cubicTo(13.7, 12, 13.95, 12.9, 14.6, 14.2)
                ..cubicTo(15.4, 15.8, 16.05, 17.4, 16.9, 20)
                ..lineTo(17.245, 21.06)
                ..lineTo(15.155, 21.74)
                ..cubicTo(14.05, 18.35, 13.4, 16.9, 12.5, 15.4)
                ..cubicTo(11.7, 14.05, 10.7, 13.7, 10.7, 12.2)
                ..lineTo(10.7, 8)
                ..close(),
            )
            ..dot(16.2, 21.4, 1.1)
            // The arms swing along.
            ..limb(const [
              Offset(11.21, 7.41),
              Offset(8.6, 9.3),
              Offset(7.5, 12.8),
            ], 1.8)
            ..limb(const [
              Offset(13.3, 7.7),
              Offset(15.1, 10.7),
              Offset(18.2, 12.3),
            ], 1.8)
            // The leg behind stands apart.
            ..limb(const [
              Offset(10.5, 16.8),
              Offset(9.8, 18.6),
              Offset(7.5, 21.4),
            ], 2.2),
  // The sun behind haze.
  AirLevel.moderate:
      (pen) =>
          pen
            ..outline(
              Path()..addArc(
                Rect.fromCircle(center: const Offset(12, 12.5), radius: 4.6),
                math.pi,
                math.pi,
              ),
            )
            ..line(12, 2.8, 12, 4.8)
            ..line(5.1, 5.6, 6.5, 7)
            ..line(18.9, 5.6, 17.5, 7)
            ..line(2.5, 12.5, 4, 12.5)
            ..line(20, 12.5, 21.5, 12.5)
            ..line(3.5, 16.5, 20.5, 16.5)
            ..line(6.5, 20.5, 17.5, 20.5),
  // A face mask.
  AirLevel.poor:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(5.5, 8)
                ..cubicTo(8.5, 7.6, 10, 5.8, 12, 5.8)
                ..cubicTo(14, 5.8, 15.5, 7.6, 18.5, 8)
                ..lineTo(18.5, 13)
                ..cubicTo(18.5, 16.5, 15.5, 19, 12, 19)
                ..cubicTo(8.5, 19, 5.5, 16.5, 5.5, 13)
                ..close(),
            )
            ..outline(
              Path()
                ..moveTo(5.5, 8.8)
                ..cubicTo(0.6, 8.2, 0.6, 14.6, 6, 14.4),
            )
            ..outline(
              Path()
                ..moveTo(18.5, 8.8)
                ..cubicTo(23.4, 8.2, 23.4, 14.6, 18, 14.4),
            )
            ..line(9, 11, 15, 11)
            ..line(9, 14.6, 15, 14.6),
  // A gas mask.
  AirLevel.veryPoor:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(8.2, 16.5)
                ..cubicTo(1.5, 12, 4, 2.5, 12, 2.5)
                ..cubicTo(20, 2.5, 22.5, 12, 15.8, 16.5),
            )
            ..ring(8.7, 9.2, 1.9)
            ..ring(15.3, 9.2, 1.9)
            ..ring(12, 17.5, 3.9)
            ..dot(12, 17.5, 1.3),
};

final Map<Pollutant, _Draw> _pollutantIcons = {
  // Many specks.
  Pollutant.fineDust: (pen) {
    for (final (x, y) in [
      (6.0, 6.5),
      (12.0, 4.0),
      (17.5, 7.0),
      (9.5, 10.0),
      (14.5, 11.0),
      (4.5, 13.0),
      (20.0, 13.0),
      (10.5, 15.5),
      (16.0, 16.5),
      (6.5, 18.5),
      (12.5, 20.5),
    ]) {
      pen.dot(x, y, 1.35);
    }
  },
  // Fewer grains, and larger.
  Pollutant.dust:
      (pen) =>
          pen
            ..dot(8, 8, 4)
            ..dot(17, 6.5, 2.3)
            ..dot(16, 15.5, 3.6)
            ..dot(7, 17.5, 2.6)
            ..dot(12, 12.6, 1.3)
            ..dot(11.8, 20.6, 1.2),
  // The three atoms of a molecule.
  Pollutant.ozone:
      (pen) =>
          pen
            ..ring(12, 7.6, 3.9)
            ..ring(6.2, 15.6, 3.9)
            ..ring(17.8, 15.6, 3.9),
  // A car, because it mostly comes from traffic.
  Pollutant.nitrogenDioxide:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(5, 16.5)
                ..lineTo(2.8, 16.5)
                ..lineTo(2.8, 12.6)
                ..lineTo(5.4, 11.4)
                ..lineTo(7.8, 7)
                ..lineTo(15, 7)
                ..lineTo(18, 11.4)
                ..lineTo(21.2, 12.6)
                ..lineTo(21.2, 16.5)
                ..lineTo(19, 16.5)
                ..moveTo(9.4, 16.5)
                ..lineTo(14.6, 16.5)
                ..moveTo(5.4, 11.4)
                ..lineTo(18, 11.4),
            )
            ..ring(7.2, 16.8, 2)
            ..ring(16.8, 16.8, 2),
  // A factory, because it mostly comes from burning coal and oil.
  Pollutant.sulphurDioxide:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(3, 20.5)
                ..lineTo(3, 12)
                ..lineTo(8, 15)
                ..lineTo(8, 12)
                ..lineTo(13, 15)
                ..lineTo(13.6, 7.5)
                ..lineTo(17.4, 7.5)
                ..lineTo(18.4, 20.5)
                ..close(),
            )
            ..dot(17, 4, 1.7)
            ..dot(20.4, 2.9, 1.3),
  // A flame, because it comes from fires that burn badly.
  Pollutant.carbonMonoxide:
      (pen) =>
          pen
            ..outline(
              Path()
                ..moveTo(12.4, 2.6)
                ..cubicTo(13, 7.2, 18.8, 9, 18.8, 14.6)
                ..cubicTo(18.8, 18.6, 15.8, 21.4, 12, 21.4)
                ..cubicTo(8.2, 21.4, 5.2, 18.6, 5.2, 14.6)
                ..cubicTo(5.2, 11.8, 6.8, 10.2, 7.8, 8.4)
                ..cubicTo(8.4, 10.2, 9.2, 10.9, 10.2, 11.2)
                ..cubicTo(10.4, 8, 10.4, 5.4, 12.4, 2.6)
                ..close(),
            )
            ..outline(
              Path()
                ..moveTo(9.6, 17)
                ..cubicTo(9.6, 15, 11.6, 14.8, 12, 13)
                ..cubicTo(13.4, 14.4, 14.4, 15.4, 14.4, 17),
            ),
};
