import 'package:intl/intl.dart';

import 'package:climora/models/next_hour.dart';
import 'package:climora/models/units.dart';

/// Turns the raw metric values in the models into text, the way the user chose to
/// read them.
class WeatherFormat {
  const WeatherFormat(this.units, {this.twentyFourHour = true});

  final Units units;
  final bool twentyFourHour;

  String get speedUnit => switch (units.wind) {
    WindUnit.kmh => 'km/h',
    WindUnit.mph => 'mph',
    WindUnit.metresPerSecond => 'm/s',
    WindUnit.knots => 'kn',
  };

  String get pressureUnit => switch (units.pressure) {
    PressureUnit.mbar => 'mbar',
    PressureUnit.inHg => 'inHg',
    PressureUnit.mmHg => 'mmHg',
  };

  String get precipitationUnit => switch (units.precipitation) {
    PrecipitationUnit.mm => 'mm',
    PrecipitationUnit.inches => 'in',
  };

  String temperature(double celsius) {
    final degrees = switch (units.temperature) {
      TemperatureUnit.celsius => celsius,
      TemperatureUnit.fahrenheit => celsius * 9 / 5 + 32,
    };
    return '${degrees.round()}°';
  }

  String windSpeed(double metresPerSecond) {
    final speed =
        metresPerSecond *
        switch (units.wind) {
          WindUnit.kmh => 3.6,
          WindUnit.mph => 2.236936,
          WindUnit.metresPerSecond => 1,
          WindUnit.knots => 1.943844,
        };
    return '${speed.round()}';
  }

  String pressure(double hPa) => switch (units.pressure) {
    PressureUnit.mbar => NumberFormat('#,##0', 'en').format(hPa),
    PressureUnit.inHg => (hPa * 0.02953).toStringAsFixed(2),
    PressureUnit.mmHg => '${(hPa * 0.750062).round()}',
  };

  /// A total, such as a whole day's.
  String precipitation(double mm) => switch (units.precipitation) {
    PrecipitationUnit.mm => mm.toStringAsFixed(1),
    PrecipitationUnit.inches => (mm / 25.4).toStringAsFixed(2),
  };

  /// A single hour's amount, where a trace would otherwise round to zero.
  String hourlyPrecipitation(double mm) {
    if (units.precipitation == PrecipitationUnit.mm) {
      return mm < 0.25 ? '<0.25' : mm.toStringAsFixed(1);
    }
    final inches = mm / 25.4;
    return inches < 0.01 ? '<0.01' : inches.toStringAsFixed(2);
  }

  /// Units the way a screen reader should say them.
  String get spokenSpeedUnit => switch (units.wind) {
    WindUnit.kmh => 'kilometres per hour',
    WindUnit.mph => 'miles per hour',
    WindUnit.metresPerSecond => 'metres per second',
    WindUnit.knots => 'knots',
  };

  String get spokenPrecipitationUnit => switch (units.precipitation) {
    PrecipitationUnit.mm => 'millimetres',
    PrecipitationUnit.inches => 'inches',
  };

  String get spokenPressureUnit => switch (units.pressure) {
    PressureUnit.mbar => 'millibars',
    PressureUnit.inHg => 'inches of mercury',
    PressureUnit.mmHg => 'millimetres of mercury',
  };

  String time(DateTime time) =>
      DateFormat(twentyFourHour ? 'HH:mm' : 'h:mm a').format(time);

  /// A time within a few weeks of [now], with the day unless it is today.
  ///
  /// Both must be local to the same place.
  String moment(DateTime time, {required DateTime now}) {
    final clock = this.time(time);
    if (isSameDay(time, now)) return clock;
    // A weekday alone could mean this week or the next.
    final isNear = time.difference(now).inDays.abs() < 6;
    final style = isNear ? DayStyle.weekday : DayStyle.short;
    return '${formatDay(time, style, now: now)} $clock';
  }

  /// The start of an hour, kept short because many sit side by side.
  ///
  /// [now] must be the local time at the same place as [hour].
  String hour(DateTime hour, {required DateTime now}) {
    if (isSameDay(hour, now) && hour.hour == now.hour) return 'Now';
    // Some places are half an hour off, so theirs don't start at zero minutes.
    return twentyFourHour || hour.minute != 0
        ? time(hour)
        : DateFormat('h a').format(hour);
  }
}

/// Rounds down to the nearest ten percent, so a small chance isn't overstated.
String formatChance(double pop) =>
    // Nudged up first: 0.7 * 10 can come out just below 7.
    '${((pop * 10 + 1e-9).floor() * 10).clamp(0, 100)}%';

String spokenChance(double pop) =>
    '${formatChance(pop)} chance of precipitation';

/// When rain or snow starts or stops, such as "Light rain starting in 32 min".
///
/// Set [roughly] where the minutes don't count down.
String describeNextHour(NextHour next, {bool roughly = false}) {
  final NextHour(:startsIn, :stopsIn, :returnsIn, :peak, :minutes) = next;
  // The usual limits for rain, in mm per hour.
  final strength = switch (peak) {
    < 2.5 => 'Light',
    < 7.6 => 'Moderate',
    _ => 'Heavy',
  };
  final what = switch (next.kind) {
    PrecipitationKind.rain => '$strength rain',
    PrecipitationKind.snow => '$strength snow',
    PrecipitationKind.both => '$strength rain and snow',
  };

  if (startsIn > 0) {
    return '$what starting in ${roughly ? 'about ' : ''}$startsIn min';
  }
  if (stopsIn == null) {
    final length = minutes.length;
    return '$what for at least the next '
        '${length < 55 ? '$length min' : 'hour'}';
  }
  return '$what stopping in $stopsIn min'
      '${returnsIn == null ? '' : ', back in $returnsIn min'}';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

enum DayStyle {
  /// Wed
  weekday('E'),

  /// Wed 24 Sep
  short('E d MMM'),

  /// Wednesday 24 Sep
  medium('EEEE d MMM'),

  /// Wednesday 24 September
  long('EEEE d MMMM');

  const DayStyle(this.pattern);

  final String pattern;
}

String formatDay(DateTime day, DayStyle style, {required DateTime now}) =>
    isSameDay(day, now) ? 'Today' : DateFormat(style.pattern).format(day);

String describeWind(double metresPerSecond) {
  final kmPerHour = metresPerSecond * 3.6;
  if (kmPerHour < 6) return 'Calm';
  if (kmPerHour < 20) return 'Light';
  if (kmPerHour < 39) return 'Moderate';
  if (kmPerHour < 62) return 'Strong';
  if (kmPerHour < 101) return 'Storm';
  return 'Severe';
}

String describeWindDirection(double degrees) {
  if (degrees < 11 || degrees > 349) return 'From north';
  if (degrees < 80) return 'From northeast';
  if (degrees < 101) return 'From east';
  if (degrees < 170) return 'From southeast';
  if (degrees < 191) return 'From south';
  if (degrees < 260) return 'From southwest';
  if (degrees < 281) return 'From west';
  return 'From northwest';
}

/// How old weather is, or "Now" for as long as OpenWeather has nothing newer.
String formatAge(Duration age) {
  if (age.inMinutes < 10) return 'Now';
  if (age.inHours < 1) return 'Updated ${age.inMinutes} min ago';
  if (age.inDays < 2) return 'Updated ${age.inHours} h ago';
  return 'Updated ${age.inDays} days ago';
}
