import 'package:intl/intl.dart';

import 'package:climora/models/units.dart';

/// Turns the raw metric values in the models into text for one unit system.
class WeatherFormat {
  const WeatherFormat(this.units);

  final UnitSystem units;

  bool get _metric => units == UnitSystem.metric;

  String get speedUnit => _metric ? 'km/h' : 'mph';
  String get pressureUnit => _metric ? 'mbar' : 'inHg';
  String get precipitationUnit => _metric ? 'mm' : 'in';

  String temperature(double celsius) {
    final degrees = (_metric ? celsius : celsius * 9 / 5 + 32).round();
    return '$degrees°';
  }

  String windSpeed(double metresPerSecond) =>
      '${(metresPerSecond * (_metric ? 3.6 : 2.236936)).round()}';

  String pressure(double hPa) =>
      _metric
          ? NumberFormat('#,##0', 'en').format(hPa)
          : (hPa * 0.02953).toStringAsFixed(2);

  /// A total, such as a whole day's.
  String precipitation(double mm) =>
      _metric ? mm.toStringAsFixed(1) : (mm / 25.4).toStringAsFixed(2);

  /// A single hour's amount, where a trace would otherwise round to zero.
  String hourlyPrecipitation(double mm) {
    if (_metric) return mm < 0.25 ? '<0.25' : mm.toStringAsFixed(1);
    final inches = mm / 25.4;
    return inches < 0.01 ? '<0.01' : inches.toStringAsFixed(2);
  }
}

/// Rounds down to the nearest ten percent, so a small chance isn't overstated.
String formatChance(double pop) =>
    // Nudged up first: 0.7 * 10 can come out just below 7.
    '${((pop * 10 + 1e-9).floor() * 10).clamp(0, 100)}%';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String formatTime(DateTime time) => DateFormat('HH:mm').format(time);

/// [now] must be the local time at the same place as [hour].
String formatHour(DateTime hour, {required DateTime now}) =>
    isSameDay(hour, now) && hour.hour == now.hour ? 'Now' : formatTime(hour);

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

String describeUv(double uvi) {
  final index = uvi.round();
  if (index < 3) return 'Low';
  if (index < 6) return 'Moderate';
  if (index < 8) return 'High';
  if (index < 11) return 'Very high';
  return 'Extreme';
}

/// How old weather is, or "Now" for as long as OpenWeather has nothing newer.
String formatAge(Duration age) {
  if (age.inMinutes < 10) return 'Now';
  if (age.inHours < 1) return 'Updated ${age.inMinutes} min ago';
  if (age.inDays < 2) return 'Updated ${age.inHours} h ago';
  return 'Updated ${age.inDays} days ago';
}
