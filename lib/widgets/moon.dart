import 'package:material_ui/material_ui.dart';

/// The same face for every moon in the app: where each crater is and how big, in
/// moon radii. The first [_besideCloud] stay clear of the clouds in the icons.
const _craters = [
  (0.30, -0.42, 0.25),
  (-0.24, -0.66, 0.14),
  (0.70, 0.04, 0.13),
  (-0.46, -0.31, 0.10),
  (-0.36, 0.26, 0.29),
  (0.24, 0.52, 0.19),
  (0.13, 0.06, 0.09),
  (-0.10, 0.74, 0.10),
  (-0.74, 0.05, 0.08),
  (0.58, 0.38, 0.08),
];
const _besideCloud = 4;

/// Draws craters on a moon of this [color], with the light from the top left.
void paintCraters(
  Canvas canvas,
  Offset center,
  double radius,
  Color color, {
  double opacity = 1,
  bool besideCloud = false,
}) {
  final isDark = color.computeLuminance() < 0.3;
  Paint shade(Color towards, double amount) =>
      Paint()
        ..color = Color.lerp(
          color,
          towards,
          amount,
        )!.withValues(alpha: opacity);
  final floor =
      isDark ? shade(Colors.white, 0.13) : shade(const Color(0xff8a5a00), 0.2);
  final shadow =
      isDark ? shade(Colors.black, 0.3) : shade(const Color(0xff7a4a00), 0.36);
  final rim = shade(Colors.white, isDark ? 0.28 : 0.55);

  for (final (x, y, size) in _craters.take(
    besideCloud ? _besideCloud : _craters.length,
  )) {
    final at = center + Offset(x, y) * radius;
    final r = size * radius;
    Path disc(double shift) =>
        Path()..addOval(
          Rect.fromCircle(center: at + Offset(shift, shift) * r, radius: r),
        );
    canvas
      ..drawPath(disc(0.13), rim)
      ..drawPath(disc(0), floor)
      ..drawPath(
        Path.combine(PathOperation.difference, disc(0), disc(0.3)),
        shadow,
      );
  }
}

/// Puts craters on the moon in the weather icon called [icon].
class IconMoonPainter extends CustomPainter {
  const IconMoonPainter(this.icon, {required this.color});

  /// Where the moon is in each picture, which are all 100 pixels wide.
  static const _moons = {
    '01n': (Offset(50.5, 50.5), 24.5),
    '02n': (Offset(65.5, 46.5), 17.5),
    '10n': (Offset(62, 39), 14.0),
  };

  static bool hasMoon(String icon) => _moons.containsKey(icon);

  final String icon;

  /// The colour of the moon itself.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final (center, radius) = _moons[icon]!;
    canvas.scale(size.width / 100);
    paintCraters(canvas, center, radius, color, besideCloud: icon != '01n');
  }

  @override
  bool shouldRepaint(IconMoonPainter old) =>
      icon != old.icon || color != old.color;
}
