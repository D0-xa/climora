import 'package:flutter/foundation.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'open_weather_api.dart';
import 'weather_exception.dart';
import 'weather_parser.dart';

/// Loads weather and places as app models. Throws [WeatherException].
class WeatherRepository {
  const WeatherRepository(this._api, {required this.now});

  final OpenWeatherApi _api;
  final DateTime Function() now;

  /// Pass [city] when the place is already known, to save looking up its name.
  ///
  /// Only One Call has to succeed. Without the hourly forecast the later days
  /// lose their hours, and without a name the place is "Current location".
  Future<Forecast> forecast({
    required double lat,
    required double lon,
    City? city,
  }) async {
    final hourlyRequest = _orNull(_api.hourly(lat, lon));
    final cityRequest = city == null ? _orNull(cityAt(lat, lon)) : null;
    final oneCall = await _api.oneCall(lat, lon);
    final hourly = await hourlyRequest;
    final place = city ?? await cityRequest;

    return _parse(
      () => parseForecast(
        city: place ?? City(name: _fallbackName(hourly), lat: lat, lon: lon),
        oneCall: oneCall,
        hourly: hourly,
        fetchedAt: now(),
      ),
    );
  }

  Future<CityWeather> cityWeather(City city) async {
    final current = await _api.current(city.lat, city.lon);
    return _parse(() => parseCityWeather(city, current));
  }

  /// The named place at these coordinates, or null far from any town.
  Future<City?> cityAt(double lat, double lon) async {
    final places = await _api.placesAt(lat, lon);
    final city = places.map(parseCity).nonNulls.firstOrNull;
    if (city == null) return null;

    // Keep the coordinates asked for, not the town centre's.
    return City(
      name: city.name,
      lat: lat,
      lon: lon,
      state: city.state,
      country: city.country,
    );
  }

  Future<List<City>> search(String text) async {
    final List<Json> places;
    try {
      places = await _api.placesNamed(text);
    } on WeatherException catch (e) {
      // OpenWeather rejects text it can't look up, such as a lone comma.
      if (e.failure == WeatherFailure.badRequest) return const [];
      rethrow;
    }

    final cities = <City>[];
    for (final city in places.map(parseCity).nonNulls) {
      if (!cities.any(city.isSamePlace)) cities.add(city);
    }
    return cities;
  }

  static String _fallbackName(Json? hourly) {
    if (hourly case {'city': {'name': final String name}} when name != '') {
      return name;
    }
    return 'Current location';
  }

  static Future<T?> _orNull<T>(Future<T?> request) async {
    try {
      return await request;
    } on WeatherException catch (e) {
      debugPrint('Optional request failed: $e');
      return null;
    }
  }

  /// Anything thrown while parsing means the response wasn't what we expect.
  static T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on Object catch (e) {
      throw WeatherException(WeatherFailure.badData, '$e');
    }
  }
}
