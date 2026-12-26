import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/models/air_quality.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

/// The five levels as one piece of glass, broken where they meet. The shard of
/// the current [level] is larger, and has its number on it. It shakes itself loose
/// when it comes on screen, to catch the eye.
class AirScale extends StatefulWidget {
  const AirScale(this.level, {super.key});

  /// How large the shard of the current level is, next to the others.
  static const selectedScale = 1.25;

  final AirLevel level;

  @override
  State<AirScale> createState() => _AirScaleState();
}

class _AirScaleState extends State<AirScale>
    with SingleTickerProviderStateMixin {
  final _key = UniqueKey();
  late final _controller = AnimationController(
    vsync: this,
    duration: ShardKick.duration,
  );
  bool _visible = false;

  /// Once for each level, not each time the user scrolls past.
  bool _waiting = true;

  @override
  void didUpdateWidget(AirScale old) {
    super.didUpdateWidget(old);
    if (old.level == widget.level) return;
    _waiting = true;
    if (_visible) _start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    _waiting = false;
    // It would otherwise play in a flash.
    if (MediaQuery.disableAnimationsOf(context)) return;
    _controller.forward(from: 0);
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction >= 0.9;
    if (_visible && _waiting) _start();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      // So the shards don't become long strips on a tablet.
      constraints: const BoxConstraints(maxWidth: 440),
      child: VisibilityDetector(
        key: _key,
        onVisibilityChanged: _onVisibilityChanged,
        child: AnimatedBuilder(
          animation: _controller,
          builder:
              (context, _) => CustomPaint(
                size: const Size.fromHeight(66),
                painter: AirScalePainter(
                  level: widget.level,
                  kick: ShardKick.at(ShardKick.duration * _controller.value),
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
    ),
  );
}

/// How far a shard is from rest while it comes loose: it rattles harder and
/// harder, springs out, and bounces back into place.
@immutable
class ShardKick {
  const ShardKick({this.growth = 0, this.angle = 0});

  factory ShardKick.at(Duration time) {
    final t = time.inMicroseconds / Duration.microsecondsPerSecond - _rest;
    if (t <= 0 || time >= duration) return const ShardKick();

    final loose = t - _shake;
    final strength =
        loose < 0 ? math.pow(t / _shake, 1.6) : math.exp(-loose * 5.5);
    return ShardKick(
      growth: loose < 0 ? 0 : _spring.x(loose),
      angle: _maxAngle * strength * math.sin(2 * math.pi * _rattles * t),
    );
  }

  static const duration = Duration(milliseconds: 2200);

  /// Seconds to notice the scale before it moves, and seconds of shaking.
  static const _rest = 0.3;
  static const _shake = 0.5;

  /// Back and forth, per second.
  static const _rattles = 10;
  static const _maxAngle = 5.5 * math.pi / 180;

  /// Starts at its normal size, but with speed. Little damping, so that it swings
  /// past it a few times.
  static final _spring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 210, damping: 6),
    0,
    0,
    4.2,
  );

  /// Added to the shard's scale.
  final double growth;

  /// In radians.
  final double angle;

  @override
  bool operator ==(Object other) =>
      other is ShardKick && other.growth == growth && other.angle == angle;

  @override
  int get hashCode => Object.hash(growth, angle);
}

@visibleForTesting
class AirScalePainter extends CustomPainter {
  const AirScalePainter({
    required this.level,
    required this.numberStyle,
    this.kick = const ShardKick(),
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

  final AirLevel level;
  final ShardKick kick;
  final TextStyle numberStyle;

  double _scaleOf(AirLevel other) =>
      other == level ? AirScale.selectedScale + kick.growth : 1;

  @override
  void paint(Canvas canvas, Size size) {
    const levels = AirLevel.values;
    final scales = levels.map(_scaleOf).toList();
    // Leaves room for the shard that is larger.
    final width = size.width / (scales.length - 1 + AirScale.selectedScale);
    // The shards make way for one another, so none covers its neighbour.
    var left = (size.width - width * scales.fold(0.0, (a, b) => a + b)) / 2;

    final centers = <double>[];
    for (final scale in scales) {
      centers.add(left + width * scale / 2);
      left += width * scale;
    }

    // The current one last, because it can touch its neighbours as it shakes.
    for (final other in [...levels.where((other) => other != level), level]) {
      final i = other.index;
      canvas
        ..save()
        ..translate(centers[i], size.height / 2)
        ..scale(scales[i]);
      if (other == level) canvas.rotate(kick.angle);
      final bounds = _paintShard(canvas, i, width);
      if (other == level) _paintNumber(canvas, bounds.center);
      canvas.restore();
    }
  }

  /// Around the canvas's origin. Returns where it is.
  Rect _paintShard(Canvas canvas, int i, double width) {
    final corners = _inset([
      for (final Offset(:dx, :dy) in [
        ..._cracks[i],
        ..._cracks[i + 1].reversed,
      ])
        Offset((dx - i - 0.5) * width, (dy - 0.5) * _height),
    ], _gap / 2 + _rounding);
    final path = Path()..addPolygon(corners, true);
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
    return path.getBounds();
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
      old.level != level || old.kick != kick || old.numberStyle != numberStyle;
}
