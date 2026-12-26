import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/weather_art.dart';

/// The picture for an OpenWeather icon code.
///
/// It always takes up its [size]. A picture without one takes up no space until it
/// has been read, so the cards around it would jump.
class WeatherIcon extends StatelessWidget {
  const WeatherIcon(this.code, {required this.size, super.key});

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    weatherIcon(code),
    width: size,
    height: size,
    // Keeps the old picture until the new one has been read.
    gaplessPlayback: true,
  );
}
