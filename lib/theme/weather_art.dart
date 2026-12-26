import 'package:material_ui/material_ui.dart';

import 'package:climora/models/air_quality.dart';

// The colours and pictures that go with the weather.

/// By default [code] itself says whether it is [night].
String weatherIcon(String code, {bool? night}) =>
    'assets/icons/${weatherIconName(code, night: night)}.png';

String weatherIconName(String code, {bool? night}) {
  // These look the same by day and by night, so there is only one image.
  const shared = ['03', '04', '09', '11', '13', '50'];
  final number = code.substring(0, 2);
  if (shared.contains(number)) return number;
  return switch (night) {
    null => code,
    true => '${number}n',
    false => '${number}d',
  };
}

/// What to draw the dark grey parts of a [weatherIcon] in on a dark background,
/// where they would hardly show. Null if it has none, or has colours that this
/// would change too.
Color? iconGlow(String code, {bool? night}) => switch (weatherIconName(
  code,
  night: night,
)) {
  // The moon.
  '01n' || '02n' => const Color(0xfff0d890),
  '04' || '09' || '10n' || '13' || '50' => const Color(0xffa9bdd3),
  _ => null,
};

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

/// With [Stars] in front at night.
bool isClear(int id) => id == 800 || id == 801;

bool isSnow(int id) => id >= 600 && id < 700;

/// The header picture for an OpenWeather condition code.
String skyImage(int id, {required bool dark}) {
  final name = switch (id) {
    < 300 => 'Storm',
    < 500 => 'Rain',
    < 600 => 'Storm',
    // With [Snowfall] in front.
    < 700 => 'Cloudy',
    < 800 => 'Cloudy',
    _ when isClear(id) => 'Clear',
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

/// The picture for an alert's most telling tag. OpenWeather doesn't list the tags
/// it uses, so these match on words, and anything else gets a warning sign.
IconData alertIcon(List<String> tags) {
  final all = tags.join(' ').toLowerCase();
  for (final (words, icon) in const [
    (['tornado'], Icons.tornado),
    (['hurricane', 'typhoon', 'cyclone', 'tropical'], Icons.cyclone),
    (['tsunami'], Icons.tsunami),
    (['volcan'], Icons.volcano),
    (['avalanche', 'landslide'], Icons.landslide),
    (['thunder', 'lightning'], Icons.thunderstorm),
    (['fire'], Icons.local_fire_department),
    (['flood'], Icons.flood),
    (['snow'], Icons.ac_unit),
    (['low temperature', 'cold', 'frost'], Icons.severe_cold),
    (['high temperature', 'heat'], Icons.thermostat),
    (['fog'], Icons.foggy),
    (['air quality', 'dust', 'sand'], Icons.masks),
    (['coast', 'marine'], Icons.waves),
    (['wind'], Icons.air),
    (['rain'], Icons.water_drop),
  ]) {
    if (words.any(all.contains)) return icon;
  }
  return Icons.warning_amber;
}

/// The World Health Organization's levels, with the colours it gives them.
enum UvLevel {
  low('Low', Color(0xff3ea72d)),
  moderate('Moderate', Color(0xfffff300)),
  high('High', Color(0xfff18b00)),
  veryHigh('Very high', Color(0xffe53210)),
  extreme('Extreme', Color(0xffb567a4));

  const UvLevel(this.label, this.color);

  factory UvLevel.of(double index) => switch (index.round()) {
    < 3 => low,
    < 6 => moderate,
    < 8 => high,
    < 11 => veryHigh,
    _ => extreme,
  };

  final String label;
  final Color color;
}

/// The colours of [UvLevel], so that the two scales mean the same.
Color airColor(AirLevel level) => UvLevel.values[level.index].color;

/// For text on an [airColor].
const onAirColor = Colors.black;

Color humidityColor(double fraction) =>
    HSVColor.lerp(
      HSVColor.fromColor(Colors.yellowAccent),
      HSVColor.fromColor(Colors.orange.shade700),
      fraction,
    )!.toColor();
