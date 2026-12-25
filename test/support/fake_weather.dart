import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:climora/data/open_weather_api.dart';

/// 2026-12-24 14:20 UTC.
final testNow = DateTime.utc(2026, 12, 24, 14, 20);

int unix(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

List<Json> sky([int id = 803, String icon = '04d', String text = 'clouds']) => [
  {'id': id, 'icon': icon, 'description': text},
];

/// Shaped like a real One Call response, as checked against the live API.
Json oneCallJson({
  DateTime? now,
  String timezone = 'Europe/London',
  int offset = 0,
  Json current = const {},
  Json hour = const {},
  Json day = const {},
  List<Json> alerts = const [],
  List<num>? minutes,
}) {
  final at = now ?? testNow;
  final firstHour = DateTime.utc(at.year, at.month, at.day, at.hour);
  final local = at.add(Duration(seconds: offset));
  final noon = DateTime.utc(
    local.year,
    local.month,
    local.day,
    12,
  ).subtract(Duration(seconds: offset));

  return {
    'timezone': timezone,
    'timezone_offset': offset,
    'current': {
      'dt': unix(at),
      'sunrise': unix(noon.subtract(const Duration(hours: 4))),
      'sunset': unix(noon.add(const Duration(hours: 4))),
      'temp': 12.4,
      'feels_like': 11.6,
      'pressure': 1013,
      'humidity': 80,
      'dew_point': 9.2,
      'uvi': 1.2,
      'wind_speed': 5,
      'wind_deg': 45,
      'weather': sky(),
      ...current,
    },
    'hourly': [
      for (var i = 0; i < 48; i++)
        {
          'dt': unix(firstHour.add(Duration(hours: i))),
          'temp': 10 + i % 10,
          'pop': 0.4,
          'humidity': 70,
          'wind_speed': 5,
          'wind_deg': 45,
          'weather': sky(),
          ...hour,
        },
    ],
    'daily': [
      for (var i = 0; i < 8; i++)
        {
          'dt': unix(noon.add(Duration(days: i))),
          'sunrise': unix(noon.add(Duration(days: i, hours: -4))),
          'sunset': unix(noon.add(Duration(days: i, hours: 4))),
          'summary': 'summary $i',
          'temp': {'max': 20 + i, 'min': 5 + i},
          'pressure': 1013,
          'humidity': 60 + i,
          'dew_point': 9,
          'wind_speed': 5,
          'wind_deg': 45,
          'uvi': 2,
          'pop': 0.4,
          'weather': sky(),
          ...day,
        },
    ],
    // Left out in places that don't have it.
    if (minutes != null)
      'minutely': [
        for (final (i, amount) in minutes.indexed)
          {
            'dt': unix(at.add(Duration(minutes: i + 1))),
            'precipitation': amount,
          },
      ],
    // Left out when there are none.
    if (alerts.isNotEmpty) 'alerts': alerts,
  };
}

Json alertJson({
  required String event,
  required DateTime start,
  required DateTime end,
  String text = 'Take care.',
  List<String> tags = const ['Other dangers'],
}) => {
  'sender_name': 'Met Office',
  'event': event,
  'start': unix(start),
  'end': unix(end),
  'description': text,
  'tags': tags,
};

/// Like the real endpoint, starts from the next full hour.
Json hourlyJson({DateTime? now, Json hour = const {}}) {
  final at = now ?? testNow;
  final first = DateTime.utc(at.year, at.month, at.day, at.hour + 1);
  return {
    'city': {'name': 'Hourly name'},
    'list': [
      for (var i = 0; i < 96; i++)
        {
          'dt': unix(first.add(Duration(hours: i))),
          'main': {'temp': 15, 'humidity': 65},
          'wind': {'speed': 4, 'deg': 90},
          'pop': 0.2,
          'weather': sky(),
          ...hour,
        },
    ],
  };
}

Json currentJson({double temp = 18.2}) => {
  'main': {'temp': temp},
  'weather': sky(500, '10d', 'light rain'),
};

Json placeJson(
  String name, {
  double lat = 51.5,
  double lon = -0.12,
  String? state,
  String? country = 'GB',
}) => {
  'name': name,
  'lat': lat,
  'lon': lon,
  if (state != null) 'state': state,
  if (country != null) 'country': country,
};

/// A stand-in for OpenWeather. Replace a handler to change what it returns.
class FakeOpenWeather {
  /// Every request received, oldest first.
  final requests = <Uri>[];

  Object Function(Uri uri) oneCall = (_) => oneCallJson();
  Object Function(Uri uri) hourly = (_) => hourlyJson();
  Object Function(Uri uri) current = (_) => currentJson();
  Object Function(Uri uri) direct = (_) => <Json>[];
  Object Function(Uri uri) reverse =
      (_) => [placeJson('London', state: 'England')];

  /// When set, requests fail as if there were no connection.
  bool offline = false;

  /// How long each answer takes.
  Duration delay = Duration.zero;

  Iterable<String> get paths => requests.map((uri) => uri.path);

  late final api = OpenWeatherApi(
    apiKey: 'secret-key',
    client: MockClient(_respond),
  );

  Future<http.Response> _respond(http.Request request) async {
    final uri = request.url;
    requests.add(uri);
    if (offline) throw http.ClientException('No route to host', uri);
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final handler = switch (uri.path) {
      '/data/3.0/onecall' => oneCall,
      '/data/2.5/forecast/hourly' => hourly,
      '/data/2.5/weather' => current,
      '/geo/1.0/direct' => direct,
      '/geo/1.0/reverse' => reverse,
      _ => throw StateError('Unexpected request: ${uri.path}'),
    };
    final result = handler(uri);
    if (result is http.Response) return result;
    return http.Response.bytes(utf8.encode(jsonEncode(result)), 200);
  }
}
