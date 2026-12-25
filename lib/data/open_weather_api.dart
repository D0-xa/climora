import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'weather_exception.dart';

typedef Json = Map<String, dynamic>;

/// Talks to OpenWeather and returns decoded JSON, or throws a
/// [WeatherException].
///
/// Everything is requested in metric units and converted for display.
class OpenWeatherApi {
  OpenWeatherApi({
    required this.apiKey,
    required this.client,
    this.timeout = const Duration(seconds: 15),
  });

  static const _host = 'pro.openweathermap.org';

  final String apiKey;
  final http.Client client;
  final Duration timeout;

  /// Current weather, 60 minutes, 48 hours, 8 days and alerts. OpenWeather updates
  /// it every 10 minutes. https://openweathermap.org/api/one-call-3
  Future<Json> oneCall(double lat, double lon) => _getMap('data/3.0/onecall', {
    ..._at(lat, lon),
    'units': 'metric',
  });

  /// 96 hours, starting from the next full hour.
  /// https://openweathermap.org/api/hourly-forecast
  Future<Json> hourly(double lat, double lon) => _getMap(
    'data/2.5/forecast/hourly',
    {..._at(lat, lon), 'units': 'metric'},
  );

  /// 96 hours of air quality, starting with the current hour.
  /// https://openweathermap.org/api/air-pollution
  Future<Json> air(double lat, double lon) =>
      _getMap('data/2.5/air_pollution/forecast', _at(lat, lon));

  /// Current weather only. Far lighter than [oneCall], and not billed as a One
  /// Call request. https://openweathermap.org/current
  Future<Json> current(double lat, double lon) =>
      _getMap('data/2.5/weather', {..._at(lat, lon), 'units': 'metric'});

  /// Places matching a name. The API returns 5 at most.
  /// https://openweathermap.org/api/geocoding-api
  Future<List<Json>> placesNamed(String name) =>
      _getList('geo/1.0/direct', {'q': name, 'limit': '5'});

  /// The place at these coordinates. Empty far from any town.
  Future<List<Json>> placesAt(double lat, double lon) =>
      _getList('geo/1.0/reverse', {..._at(lat, lon), 'limit': '1'});

  Map<String, String> _at(double lat, double lon) => {
    'lat': '$lat',
    'lon': '$lon',
  };

  Future<Json> _getMap(String path, Map<String, String> query) async {
    final data = await _get(path, query);
    if (data is Json) return data;
    throw WeatherException(WeatherFailure.badData, '$path: not an object');
  }

  Future<List<Json>> _getList(String path, Map<String, String> query) async {
    final data = await _get(path, query);
    if (data is List) return data.whereType<Json>().toList();
    throw WeatherException(WeatherFailure.badData, '$path: not a list');
  }

  Future<Object?> _get(String path, Map<String, String> query) async {
    final uri = Uri.https(_host, path, {...query, 'appid': apiKey});

    final http.Response response;
    try {
      response = await client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw WeatherException(WeatherFailure.timeout, path);
    } on Exception catch (e) {
      // Only the type: the message can include the URL, and so the API key.
      throw WeatherException(
        WeatherFailure.offline,
        '$path: ${e.runtimeType}',
      );
    }

    final failure = switch (response.statusCode) {
      200 => null,
      401 => WeatherFailure.badKey,
      429 => WeatherFailure.rateLimited,
      400 || 404 => WeatherFailure.badRequest,
      _ => WeatherFailure.server,
    };
    if (failure != null) {
      throw WeatherException(failure, '$path: ${response.statusCode}');
    }

    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw WeatherException(WeatherFailure.badData, '$path: invalid JSON');
    }
  }
}
