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

  /// The start of the text on one line, or empty without any. It says what the
  /// alert is about when [event] doesn't, as in "Yellow Warning".
  String get preview =>
      texts.isEmpty
          ? ''
          : texts.first
              .replaceAll(RegExp(r'\s+'), ' ')
              // How every part of a US alert starts.
              .replaceFirst(RegExp(r'^\* WHAT\.\.\.'), '');

  /// The same for as long as the agency keeps the alert going, also if it changes
  /// the text or the times.
  String get id => '$event|$sender';

  /// [now] must be the local time at the place.
  bool isInForce(DateTime now) => !start.isAfter(now);
}
