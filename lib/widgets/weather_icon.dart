import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'moon.dart';

/// The picture for an OpenWeather icon code.
///
/// It always takes up its [size]. A picture without one takes up no space until it
/// has been read, so the cards around it would jump.
class WeatherIcon extends StatelessWidget {
  const WeatherIcon(this.code, {required this.size, this.night, super.key});

  final String code;

  /// Whether the sun is down, if that is known better than from the [code]. It is
  /// from when the weather was fetched, and wrong near the poles.
  final bool? night;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glow = context.isDark ? iconGlow(code, night: night) : null;
    final name = weatherIconName(code, night: night);

    return Image.asset(
      weatherIcon(code, night: night),
      width: size,
      height: size,
      // Keeps the old picture until the new one has been read.
      gaplessPlayback: true,
      frameBuilder:
          (context, picture, frame, wasReady) => CustomPaint(
            // Not before the moon itself is there.
            foregroundPainter:
                IconMoonPainter.hasMoon(name) && (wasReady || frame != null)
                    ? IconMoonPainter(name, color: glow ?? _darkGrey)
                    : null,
            child: ColorFiltered(
              colorFilter: glow == null ? _unchanged : _recolour(glow),
              child: picture,
            ),
          ),
    );
  }

  /// The dark grey in the pictures.
  static const _darkGrey = Color(0xff4a4a4b);

  static const _unchanged = ColorFilter.mode(
    Colors.transparent,
    BlendMode.dst,
  );

  /// Turns the dark grey of the pictures into [glow], and leaves the light grey of
  /// the clouds as it is.
  static ColorFilter _recolour(Color glow) {
    const dark = 74.0;
    const light = 240.0;
    List<double> row(int channel, double value) {
      final factor = (light - value * 255) / (light - dark);
      return [
        for (var i = 0; i < 4; i++) i == channel ? factor : 0,
        light - light * factor,
      ];
    }

    return ColorFilter.matrix([
      ...row(0, glow.r),
      ...row(1, glow.g),
      ...row(2, glow.b),
      ...const [0, 0, 0, 1, 0],
    ]);
  }
}
