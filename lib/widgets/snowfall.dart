import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Falling snow, in front of the picture in the header.
class Snowfall extends StatefulWidget {
  const Snowfall({required this.id, super.key});

  /// The OpenWeather condition code, which says how heavy the snow is.
  final int id;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  final _key = UniqueKey();

  /// In seconds. Starts well in, so the first frame is already full of snow.
  final _time = ValueNotifier(100.0);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  bool _still = false;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _update();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  /// Drawing every frame costs battery, so it stops when scrolled out of sight.
  void _update() {
    final shouldRun = _visible && !_still;
    if (shouldRun == _ticker.isActive) return;
    if (shouldRun) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    _time.value += (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction > 0;
    _update();
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
    key: _key,
    onVisibilityChanged: _onVisibilityChanged,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: SnowPainter(
          time: _time,
          flakes: switch (widget.id) {
            600 || 612 || 615 || 620 => 45,
            602 || 622 => 150,
            _ => 90,
          },
        ),
      ),
    ),
  );
}

class SnowPainter extends CustomPainter {
  SnowPainter({required this.time, required this.flakes})
    : super(repaint: time);

  final ValueNotifier<double> time;

  /// How many on a phone. Wider screens get more.
  final int flakes;

  @override
  void paint(Canvas canvas, Size size) {
    // The same each time, so the flakes don't jump when something rebuilds.
    final random = math.Random(7);
    final paint = Paint();
    final count = (flakes * size.width / 400).round();

    for (var i = 0; i < count; i++) {
      // Nearer flakes are larger, faster and clearer.
      final near = random.nextDouble();
      final radius = 1 + 2.2 * near;
      final speed = 22 + 45 * near;
      final start = random.nextDouble();
      final column = random.nextDouble();
      final sway = random.nextDouble() * 2 * math.pi;

      final fallen = (start * size.height + speed * time.value) % size.height;
      final x =
          column * size.width + 10 * math.sin(sway + time.value * (0.4 + near));
      // Gone before the picture fades into the page.
      final fade = ((1 - fallen / size.height) / 0.2).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: (0.45 + 0.5 * near) * fade);
      canvas.drawCircle(Offset(x, fallen), radius, paint);
    }
  }

  @override
  bool shouldRepaint(SnowPainter old) =>
      time != old.time || flakes != old.flakes;
}
