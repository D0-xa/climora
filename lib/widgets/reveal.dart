import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Animates [values] from what was last shown to what they are now, waiting
/// until it is on screen so that the change isn't missed.
///
/// The first time, it starts from [initial], or from zero.
class Reveal extends StatefulWidget {
  const Reveal({
    required this.values,
    required this.builder,
    this.initial,
    this.period,
    this.curve = Curves.easeInOut,
    super.key,
  });

  final List<double> values;
  final Widget Function(BuildContext context, List<double> values) builder;
  final List<double>? initial;

  /// For values that wrap around, such as 360 for degrees. They then take the
  /// short way: from 350 to 10 is a step of 20, not of 340.
  final double? period;
  final Curve curve;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  /// Unique, because the same card can be on two screens at once.
  final _key = UniqueKey();

  late final _controller = AnimationController(
    vsync: this,
    duration: Durations.extralong4,
  );
  late final _progress = CurvedAnimation(
    parent: _controller,
    curve: widget.curve,
  );

  late List<double> _from =
      widget.initial ?? List.filled(widget.values.length, 0);
  late List<double> _to = _from;
  bool _visible = false;

  /// Whether [_to] is behind the widget's values.
  bool _waiting = true;

  List<double> get _shown => [
    for (final (i, from) in _from.indexed)
      from + (_to[i] - from) * _progress.value,
  ];

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    if (listEquals(widget.values, old.values)) return;
    _waiting = true;
    if (_visible) _start();
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    _waiting = false;
    _from = _shown;
    _to = [
      for (final (i, value) in widget.values.indexed) _target(_from[i], value),
    ];
    _controller.forward(from: 0);
  }

  double _target(double from, double value) {
    final period = widget.period;
    if (period == null) return value;
    return from + (value - from + period / 2) % period - period / 2;
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction >= 0.5;
    if (_visible && _waiting) _start();
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
    key: _key,
    onVisibilityChanged: _onVisibilityChanged,
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => widget.builder(context, _shown),
    ),
  );
}
