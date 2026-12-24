import 'package:material_ui/material_ui.dart';

// The colours and pictures that go with the weather.

String weatherIcon(String code) {
  // These look the same by day and by night, so there is only one image.
  const shared = ['03', '04', '09', '11', '13', '50'];
  final number = code.substring(0, 2);
  return 'assets/icons/${shared.contains(number) ? number : code}.png';
}

/// The page colour for an OpenWeather condition code.
Color skyColor(int id, {required bool dark}) {
  final (light, night) = switch (id) {
    < 300 => (0xffc0cde0, 0xff29343d),
    < 500 => (0xffd7e3f4, 0xff364451),
    < 600 => (0xffb9c7dc, 0xff2d3944),
    < 700 => (0xffe7eef8, 0xff313e4b),
    < 800 => (0xffc6cdd8, 0xff3f4851),
    800 => (0xffcee3ff, 0xff004b75),
    _ => (0xffe0edff, 0xff384351),
  };
  return Color(dark ? night : light);
}

/// The header picture for an OpenWeather condition code.
String skyImage(int id, {required bool dark}) {
  final name = switch (id) {
    < 300 => 'Storm',
    < 500 => 'Rain',
    < 600 => 'Storm',
    < 700 => 'Rain',
    < 800 => 'Cloudy',
    < 802 => 'Clear',
    _ => 'Cloudy',
  };
  return 'assets/images/$name${dark ? '_dark' : ''}.jpg';
}

String windImage(double metresPerSecond, {required bool dark}) {
  final name = switch (metresPerSecond * 3.6) {
    < 6 => 'calm',
    < 20 => 'light',
    < 62 => 'moderate',
    _ => 'storm',
  };
  return 'assets/images/$name${dark ? '_dark' : ''}.png';
}

Color uvColor(double uvi) => switch (uvi.round()) {
  < 2 => Colors.lime,
  2 => Colors.lightGreen,
  < 5 => Colors.yellow,
  5 => Colors.orange,
  < 8 => Colors.redAccent,
  8 => Colors.deepOrange,
  < 11 => Colors.purpleAccent,
  _ => Colors.deepPurpleAccent,
};

Color humidityColor(double fraction) =>
    HSVColor.lerp(
      HSVColor.fromColor(Colors.yellowAccent),
      HSVColor.fromColor(Colors.orange.shade700),
      fraction,
    )!.toColor();
