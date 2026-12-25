import 'package:climora/models/place_clock.dart';
import 'package:climora/models/weather_alert.dart';

import 'open_weather_api.dart' show Json;

/// Reads the alerts from a One Call response, soonest first.
///
/// Agencies often split one warning into parts that overlap or follow each
/// other, so those become one. An alert that can't be read is skipped, because
/// it must never stop the forecast.
List<WeatherAlert> parseAlerts(Object? json, PlaceClock clock) {
  if (json is! List) return const [];

  final parts =
      json
          .whereType<Json>()
          .map((alert) => _parseAlert(alert, clock))
          .nonNulls
          .toList()
        ..sort((a, b) {
          final byStart = a.start.compareTo(b.start);
          return byStart != 0 ? byStart : a.end.compareTo(b.end);
        });

  final alerts = <WeatherAlert>[];
  for (final part in parts) {
    final i = alerts.indexWhere((alert) => _continues(alert, part));
    if (i < 0) {
      alerts.add(part);
    } else {
      alerts[i] = _join(alerts[i], part);
    }
  }
  return alerts;
}

WeatherAlert? _parseAlert(Json alert, PlaceClock clock) {
  if (alert case {'start': final num start, 'end': final num end}) {
    final text = _string(alert['description']);
    final tags = switch (alert['tags']) {
      final List<dynamic> tags => tags.whereType<String>().toList(),
      _ => const <String>[],
    };
    final event = _string(alert['event']);
    return WeatherAlert(
      event:
          event.isEmpty
              ? 'Weather alert'
              : event[0].toUpperCase() + event.substring(1),
      sender: _string(alert['sender_name']),
      start: clock.fromUnix(start.toInt()),
      end: clock.fromUnix(end.toInt()),
      texts: [if (text.isNotEmpty) unwrapText(text)],
      tags: tags,
    );
  }
  return null;
}

String _string(Object? value) => value is String ? value.trim() : '';

/// Whether [part] starts before [alert] is over. Some agencies end one part a
/// second or a minute before the next.
bool _continues(WeatherAlert alert, WeatherAlert part) =>
    alert.event == part.event &&
    alert.sender == part.sender &&
    !part.start.isAfter(alert.end.add(const Duration(minutes: 1)));

WeatherAlert _join(WeatherAlert a, WeatherAlert b) => WeatherAlert(
  event: a.event,
  sender: a.sender,
  start: a.start,
  end: b.end.isAfter(a.end) ? b.end : a.end,
  texts: {...a.texts, ...b.texts}.toList(),
  tags: {...a.tags, ...b.tags}.toList(),
);

/// Undoes the line breaks that some agencies, mostly in the US, put at a fixed
/// width, which would leave ragged lines on a phone. A line that ends well before
/// that width was ended on purpose, so its break is kept.
String unwrapText(String text) {
  final lines = [
    for (final line in text.split('\n'))
      // Separators left over from the agency's own format.
      if (!_separator.hasMatch(line.trim())) line.trim(),
  ];
  final width = lines.fold(0, (most, l) => l.length > most ? l.length : most);
  // Shorter ones were never wrapped, and longer ones not at a fixed width.
  final isWrapped = width >= 60 && width <= 80;

  final result = StringBuffer();
  for (final (i, line) in lines.indexed) {
    if (i > 0) {
      final before = lines[i - 1];
      final word = line.split(' ').first;
      final joins =
          isWrapped &&
          before.isNotEmpty &&
          line.isNotEmpty &&
          !line.startsWith(_bullet) &&
          // Some lines are wrapped a few letters early.
          before.length + 1 + word.length > width * 0.8;
      result.write(joins ? ' ' : '\n');
    }
    result.write(line);
  }
  return result.toString().replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

final _separator = RegExp(r'^[#&$]+$');
final _bullet = RegExp(r'[*•-] ');
