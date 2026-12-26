import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_motion.dart';

/// Twinkling stars for a clear night, and now and then a shooting star.
class Stars extends StatelessWidget {
  const Stars({super.key});

  @override
  Widget build(BuildContext context) =>
      SkyMotion(painter: (time) => StarPainter(time: time));
}

class StarPainter extends CustomPainter {
  StarPainter({required this.time}) : super(repaint: time);

  final ValueNotifier<double> time;

  /// The clouds in the picture start below this share of its height.
  static const _sky = 0.62;

  /// Seconds between shooting stars, and how long one lasts.
  static const wait = 24.0;
  static const _flight = 0.9;

  /// How far the shooting star of this moment has come, from 0 to 1, or null when
  /// there is none. It crosses late in each wait, so never as the app opens.
  static double? flightAt(double time) {
    final progress = (time % wait - (wait - 6)) / _flight;
    return progress > 0 && progress < 1 ? progress : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The same each time, so the stars don't jump when something rebuilds.
    final random = math.Random(11);
    final paint = Paint();
    final count = (55 * size.width / 400).round();

    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * size.width;
      final down = random.nextDouble();
      // Most stars are faint.
      final bright = math.pow(random.nextDouble(), 2.5).toDouble();
      final phase = random.nextDouble() * 2 * math.pi;
      final pace = 0.6 + 1.4 * random.nextDouble();

      final twinkle = 0.75 + 0.25 * math.sin(phase + pace * time.value);
      // Fainter near the horizon, like real ones.
      final height = ((1 - down) / 0.35).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(
        alpha: (0.25 + 0.5 * bright) * twinkle * height,
      );
      canvas.drawCircle(
        Offset(x, down * size.height * _sky),
        0.5 + 0.6 * bright,
        paint,
      );
    }

    final progress = flightAt(time.value);
    if (progress != null) _paintShootingStar(canvas, size, progress);
  }

  void _paintShootingStar(Canvas canvas, Size size, double progress) {
    // Somewhere else each time.
    final random = math.Random(time.value ~/ wait);
    final goesRight = random.nextBool();
    final start = Offset(
      size.width * (0.1 + 0.4 * random.nextDouble()),
      size.height * (0.06 + 0.16 * random.nextDouble()),
    );
    final path = Offset(size.width * 0.42, size.height * 0.2);
    final head = start + path * Curves.easeOut.transform(progress);
    final tail = head - path * 0.45 * math.sin(progress * math.pi);

    Offset at(Offset point) =>
        goesRight ? point : Offset(size.width - point.dx, point.dy);
    final line = Rect.fromPoints(at(tail), at(head));
    if (line.isEmpty) return;
    final glow = Colors.white.withValues(
      alpha: 0.9 * math.sin(progress * math.pi),
    );
    canvas.drawLine(
      at(tail),
      at(head),
      Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: goesRight ? Alignment.topLeft : Alignment.topRight,
          end: goesRight ? Alignment.bottomRight : Alignment.bottomLeft,
          colors: [glow.withValues(alpha: 0), glow],
        ).createShader(line),
    );
  }

  @override
  bool shouldRepaint(StarPainter old) => time != old.time;
}
