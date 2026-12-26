import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_motion.dart';

/// Falling snow, in front of the picture in the header.
class Snowfall extends StatelessWidget {
  const Snowfall({required this.id, super.key});

  /// The OpenWeather condition code, which says how heavy the snow is.
  final int id;

  @override
  Widget build(BuildContext context) => SkyMotion(
    painter:
        (time) => SnowPainter(
          time: time,
          flakes: switch (id) {
            600 || 612 || 615 || 620 => 45,
            602 || 622 => 150,
            _ => 90,
          },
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
