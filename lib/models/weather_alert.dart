import 'package:flutter/foundation.dart';

/// A warning from a national weather agency.
@immutable
class WeatherAlert {
  const WeatherAlert({
    required this.event,
    required this.sender,
    required this.start,
    required this.end,
    required this.texts,
    required this.tags,
  });

  /// What the agency calls it, sometimes in the local language. There is no
  /// severity to go with it, because OpenWeather doesn't send one.
  final String event;

  /// The agency, or empty if unknown.
  final String sender;

  /// Wall-clock times at the place, like those in the forecast.
  final DateTime start;
  final DateTime end;

  /// Several when the agency split it into parts. Some alerts have none.
  final List<String> texts;

  /// OpenWeather's own names for the kinds of danger, such as `Snow/Ice`.
  final List<String> tags;

  /// [now] must be the local time at the place.
  bool isInForce(DateTime now) => !start.isAfter(now);
}
