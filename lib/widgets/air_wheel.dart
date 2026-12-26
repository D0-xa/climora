import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'air_icons.dart';

/// A slice for each level, around the current one's number. How full a slice is
/// says how far the worst pollutant at that level is towards the next. Tapping
/// one selects it.
class AirWheel extends ConsumerStatefulWidget {
  const AirWheel(
    this.air, {
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final AirQuality air;
  final AirLevel? selected;

  /// Called with null when the user taps the selected slice again.
  final ValueChanged<AirLevel?> onSelect;

  @override
  ConsumerState<AirWheel> createState() => _AirWheelState();
}

class _AirWheelState extends ConsumerState<AirWheel>
    with TickerProviderStateMixin {
  static const _slices = AirLevel.values;

  /// Seconds between one slice starting to fill and the next.
  static const _stagger = 0.13;

  /// The page slides in first.
  static const _start = 0.25;

  /// Seconds that filling and standing out take, until the springs are still.
  static const _fillTime = 3.0;
  static const _liftTime = 1.3;

  late final _fill = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_fillTime * 1000).round()),
  )..forward();
  late final _lift = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_liftTime * 1000).round()),
  );

  /// How full each slice was, and is about to be. Null is empty.
  late List<double> _fillFrom = List.filled(_slices.length, 0);
  late List<double> _fillTo = _targets;

  /// How far each slice stands out, from 0 to 1.
  List<double> _liftFrom = List.filled(_slices.length, 0);
  List<double> _liftTo = List.filled(_slices.length, 0);

  /// Whether another slice is selected, from 0 to 1.
  double _fadeFrom = 0;
  double _fadeTo = 0;

  List<double> get _targets => [
    for (final level in _slices) sliceSize(widget.air.progressAt(level)),
  ];

  List<double> get _filled => [
    for (final (i, from) in _fillFrom.indexed)
      from +
          (_fillTo[i] - from) *
              _settle(
                _fillSpring,
                _fill.value * _fillTime - _start - i * _stagger,
              ),
  ];

  List<double> get _lifted => [
    for (final (i, from) in _liftFrom.indexed)
      from +
          (_liftTo[i] - from) * _settle(_liftSpring, _lift.value * _liftTime),
  ];

  double get _faded =>
      _fadeFrom +
      (_fadeTo - _fadeFrom) *
          Curves.easeOut.transform((_lift.value * _liftTime * 4).clamp(0, 1));

  /// From 0 to 1 like a weight on a spring, going a little past 1 first.
  static double _settle(SpringSimulation spring, double seconds) =>
      seconds <= 0 ? 0 : spring.x(seconds);
  static final _fillSpring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 42, damping: 6.8),
    0,
    1,
    0,
  );
  static final _liftSpring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 130, damping: 13),
    0,
    1,
    0,
  );

  @override
  void didUpdateWidget(AirWheel old) {
    super.didUpdateWidget(old);
    if (old.air != widget.air) {
      _fillFrom = _filled;
      _fillTo = _targets;
      _fill.forward(from: 0);
    }
    if (old.selected != widget.selected) {
      _liftFrom = _lifted;
      _fadeFrom = _faded;
      _liftTo = [for (final l in _slices) l == widget.selected ? 1 : 0];
      _fadeTo = widget.selected == null ? 0 : 1;
      _lift.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _select(AirLevel? level) {
    if (level == widget.selected) level = null;
    if (level == widget.selected) return;
    HapticFeedback.selectionClick();
    widget.onSelect(level);
  }

  void _onTap(Offset position, double size) {
    final from = position - Offset(size / 2, size / 2);
    final radius = from.distance / (size / 2);
    // The middle and the corners select nothing.
    if (radius < _Slice.hole || radius > 1) return _select(null);
    final turn = (from.direction + math.pi / 2) / (2 * math.pi);
    _select(_slices[(turn * _slices.length).round() % _slices.length]);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) => _onTap(details.localPosition, size),
            child: AnimatedBuilder(
              animation: Listenable.merge([_fill, _lift]),
              builder:
                  (context, _) => CustomPaint(
                    size: Size.square(size),
                    painter: AirWheelPainter(
                      air: widget.air,
                      format: ref.watch(formatProvider),
                      fills: _filled,
                      lifts: _lifted,
                      fade: _faded,
                      selected: widget.selected,
                      onSelect: _select,
                      background: context.colors.dialogTile,
                      emptyIcon: context.colors.muted,
                      number: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 44 * context.textScale.clamp(0.8, 1.3),
                        fontWeight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
            ),
          );
        },
      ),
    ),
  );
}

/// How far out the solid part of a slice goes, from 0 to 1, for a [progress]
/// through its level. The first part is always there, as a base for the icon, so
/// that a level that has only just begun doesn't look empty.
double sliceSize(double? progress) =>
    progress == null ? 0 : _sliceBase + (1 - _sliceBase) * progress;
const _sliceBase = 0.4;

@visibleForTesting
class AirWheelPainter extends CustomPainter {
  const AirWheelPainter({
    required this.air,
    required this.format,
    required this.fills,
    required this.lifts,
    required this.fade,
    required this.selected,
    required this.onSelect,
    required this.background,
    required this.emptyIcon,
    required this.number,
  });

  final AirQuality air;

  /// For screen readers.
  final WeatherFormat format;
  final List<double> fills;
  final List<double> lifts;
  final double fade;
  final AirLevel? selected;
  final ValueChanged<AirLevel?> onSelect;
  final Color background;
  final Color emptyIcon;
  final TextStyle number;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // The one that stands out last, over its neighbours.
    final order = [...AirLevel.values]
      ..sort((a, b) => lifts[a.index].compareTo(lifts[b.index]));
    for (final level in order) {
      _paintSlice(canvas, level, center, size.width / 2);
    }

    final text = TextPainter(
      text: TextSpan(text: '${air.level.number}', style: number),
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(canvas, center - text.size.center(Offset.zero))
      ..dispose();
  }

  void _paintSlice(Canvas canvas, AirLevel level, Offset center, double full) {
    final lift = lifts[level.index];
    final slice = _Slice(level, full);
    // How far it steps back for the selected one.
    final back = (fade - lift).clamp(0.0, 1.0);
    Color tone(Color color, double strength) =>
        Color.lerp(background, color, strength * (1 - 0.6 * back))!;
    final color = airColor(level);

    canvas
      ..save()
      ..translate(center.dx, center.dy);
    final out = slice.direction * (full * 0.035 * lift);
    canvas.translate(out.dx, out.dy);
    // Grows around its own middle.
    final middle = slice.direction * (full * 0.62);
    canvas
      ..translate(middle.dx, middle.dy)
      ..scale(1 + 0.09 * lift - 0.03 * back)
      ..translate(-middle.dx, -middle.dy);

    slice.paint(canvas, 1, tone(color, 0.2));
    final fill = fills[level.index];
    slice.paint(canvas, fill.clamp(0, 1.04), tone(color, 1));

    final icon = Rect.fromCenter(
      center: slice.direction * (full * 0.425),
      width: full * 0.17,
      height: full * 0.17,
    );
    final solid = (fill / _sliceBase).clamp(0.0, 1.0);
    paintLevelIcon(
      canvas,
      level,
      icon,
      tone(Color.lerp(emptyIcon, onAirColor, solid)!, 1),
    );
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final level in AirLevel.values)
          CustomPainterSemantics(
            rect: Rect.fromCenter(
              center:
                  size.center(Offset.zero) +
                  _Slice(level, size.width / 2).direction * (size.width * 0.31),
              width: size.width * 0.3,
              height: size.width * 0.3,
            ),
            properties: SemanticsProperties(
              label: format.airSlice(air, level),
              button: true,
              selected: selected == level,
              textDirection: TextDirection.ltr,
              onTap: () => onSelect(level),
            ),
          ),
      ];

  @override
  bool shouldRebuildSemantics(AirWheelPainter oldDelegate) =>
      oldDelegate.air != air ||
      oldDelegate.selected != selected ||
      oldDelegate.format != format;

  @override
  bool shouldRepaint(AirWheelPainter old) => true;
}

/// The shape of a slice in a wheel with radius [full], around its centre.
class _Slice {
  _Slice(AirLevel level, this.full)
    : _angle = _step * level.index - math.pi / 2;

  /// The hole in the middle, compared with the wheel.
  static const hole = 0.24;

  /// Where the round end of a slice turns into its sides.
  static const _shoulder = 0.34;

  /// The wheel's slices at rest, so that one has room to stand out.
  static const _outer = 0.92;
  static final _step = 2 * math.pi / AirLevel.values.length;

  final double full;

  /// Where the slice points. The first one points up.
  final double _angle;

  Offset get direction => Offset.fromDirection(_angle);

  /// Paints it from the inside out, for [part] of its length.
  void paint(Canvas canvas, double part, Color color) {
    final from = full * _shoulder;
    final to = from + (full * _outer - from) * part;
    // Rounds the corners, by drawing a smaller shape with a thick outline.
    final corner = math.min(full * 0.115, (to - from) / 2.2);
    if (corner < 1) return;
    final gap = full * 0.018 + corner;

    // The sides are at the same distance from the next slice all along, so
    // they take up more of the circle on the inside.
    double half(double radius) =>
        _step / 2 - math.asin((gap / radius).clamp(0.0, 1.0));
    final near = from + corner;
    final far = to - corner;
    final side = Offset.fromDirection(_angle + half(near), near);
    final other = Offset.fromDirection(_angle - half(near), near);
    final tip = Offset.fromDirection(_angle, near * 0.58);
    final path =
        Path()
          ..arcTo(
            Rect.fromCircle(center: Offset.zero, radius: far),
            _angle - half(far),
            2 * half(far),
            true,
          )
          ..lineTo(side.dx, side.dy)
          // Bulges towards the middle.
          ..quadraticBezierTo(tip.dx, tip.dy, other.dx, other.dy)
          ..close();
    final paint = Paint()..color = color;
    canvas
      ..drawPath(path, paint)
      ..drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = corner * 2
          ..strokeJoin = StrokeJoin.round,
      );
  }
}
