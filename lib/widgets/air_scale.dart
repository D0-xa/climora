import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:climora/models/air_quality.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'reveal.dart';

/// The five levels as one piece of glass, broken where they meet. The shard of
/// the current [level] is larger, and has its number on it.
class AirScale extends StatelessWidget {
  const AirScale(this.level, {super.key});

  /// How large the shard of the current level is, next to the others.
  static const selectedScale = 1.25;
  static const _startScale = 0.55;

  final AirLevel level;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      // So the shards don't become long strips on a tablet.
      constraints: const BoxConstraints(maxWidth: 440),
      child: Reveal(
        // One size for each shard, so that when the level changes, one shrinks
        // back while the next one grows.
        initial: List.filled(AirLevel.values.length, _startScale),
        values: [
          for (final other in AirLevel.values)
            other == level ? selectedScale : 1,
        ],
        curve: const ElasticOutCurve(0.65),
        builder:
            (context, scales) => CustomPaint(
              size: const Size.fromHeight(66),
              painter: AirScalePainter(
                scales: scales,
                level: level,
                numberStyle: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 22 * context.textScale.clamp(1.0, 2.0),
                  fontWeight: FontWeight.w500,
                  color: onAirColor,
                  height: 1,
                ),
              ),
            ),
      ),
    ),
  );
}

@visibleForTesting
class AirScalePainter extends CustomPainter {
  const AirScalePainter({
    required this.scales,
    required this.level,
    required this.numberStyle,
  });

  static const _height = 50.0;
  static const _gap = 4.0;

  /// Takes the sharpest edge off the corners.
  static const _rounding = 2.0;

  /// The two ends of the glass and the four cracks between them, each from top to
  /// bottom. A shard is 1 wide, and the glass is 1 high.
  static const _cracks = [
    [Offset(0.1, 0.05), Offset(0, 0.66), Offset(0.07, 0.95)],
    [Offset(1.24, 0), Offset(1, 0.3), Offset(1.1, 0.52), Offset(0.84, 1)],
    [Offset(1.88, 0.07), Offset(2.17, 0.74), Offset(2.08, 0.93)],
    [Offset(3.2, 0), Offset(3.02, 0.24), Offset(3.08, 0.46), Offset(2.84, 1)],
    [Offset(3.8, 0.06), Offset(4.02, 0.32), Offset(3.96, 0.6), Offset(4.2, 1)],
    [Offset(4.93, 0.03), Offset(5, 0.28), Offset(4.84, 0.95)],
  ];

  /// How large each shard is now.
  final List<double> scales;
  final AirLevel level;
  final TextStyle numberStyle;

  @override
  void paint(Canvas canvas, Size size) {
    // Leaves room for the shard that is larger.
    final width = size.width / (scales.length - 1 + AirScale.selectedScale);
    // The shards make way for one another, so none covers its neighbour.
    var left = (size.width - width * scales.fold(0.0, (a, b) => a + b)) / 2;

    for (final (i, scale) in scales.indexed) {
      final shard = _inset([
        for (final Offset(:dx, :dy) in [
          ..._cracks[i],
          ..._cracks[i + 1].reversed,
        ])
          Offset((dx - i - 0.5) * width, (dy - 0.5) * _height),
      ], _gap / 2 + _rounding);

      canvas
        ..save()
        ..translate(left + width * scale / 2, size.height / 2)
        ..scale(scale);
      final path = Path()..addPolygon(shard, true);
      final paint = Paint()..color = airColor(AirLevel.values[i]);
      canvas
        ..drawPath(path, paint)
        ..drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = _rounding * 2
            ..strokeJoin = StrokeJoin.round,
        );
      if (i == level.index) _paintNumber(canvas, path.getBounds().center);
      canvas.restore();
      left += width * scale;
    }
  }

  void _paintNumber(Canvas canvas, Offset center) {
    final number = TextPainter(
      text: TextSpan(text: '${level.number}', style: numberStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    number
      ..paint(canvas, center - number.size.center(Offset.zero))
      ..dispose();
  }

  /// Moves every side of a shard inwards by [distance]. Making it smaller instead
  /// would leave cracks of uneven width. The corners go counterclockwise.
  static List<Offset> _inset(List<Offset> corners, double distance) {
    final count = corners.length;
    Offset direction(int i) {
      final side = corners[(i + 1) % count] - corners[i % count];
      return side / side.distance;
    }

    return [
      for (var i = 0; i < count; i++)
        () {
          final before = direction(i + count - 1);
          final after = direction(i);
          final inwards =
              Offset(before.dy, -before.dx) + Offset(after.dy, -after.dx);
          // 1 + the cosine of the turn, so that both sides move just as far.
          final turn = 1 + before.dx * after.dx + before.dy * after.dy;
          return corners[i] + inwards * (distance / math.max(turn, 0.3));
        }(),
    ];
  }

  @override
  bool shouldRepaint(AirScalePainter old) =>
      old.scales != scales ||
      old.level != level ||
      old.numberStyle != numberStyle;
}
