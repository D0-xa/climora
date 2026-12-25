import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'open_weather_api.dart';
import 'settings_store.dart';
import 'weather_exception.dart';
import 'weather_parser.dart';

/// Loads weather and places as app models. Throws [WeatherException].
class WeatherRepository {
  WeatherRepository(this._api, {required this.store, required this.now});

  /// How old a saved forecast may be and still be worth showing.
  static const maxSavedAge = Duration(hours: 24);

  /// How much longer than the weather the air quality may take.
  static const _airPatience = Duration(seconds: 2);

  final OpenWeatherApi _api;
  final SettingsStore store;
  final DateTime Function() now;

  /// What each forecast was made from, for [save]. Forgotten along with it.
  final _responses = Expando<({Json oneCall, Json? hourly, Json? air})>();

  /// Pass [city] when the place is already known, to save looking up its name.
  ///
  /// Only One Call has to succeed. Without the hourly forecast the later days
  /// lose their hours, without the air quality its card is left out, and without a
  /// name the place is "Current location".
  Future<Forecast> forecast({
    required double lat,
    required double lon,
    City? city,
  }) async {
    final hourlyRequest = _orNull(_api.hourly(lat, lon));
    final airRequest = _orNull(_api.air(lat, lon));
    final cityRequest = city == null ? _orNull(cityAt(lat, lon)) : null;
    final oneCall = await _api.oneCall(lat, lon);
    final hourly = await hourlyRequest;
    final place = city ?? await cityRequest;
    final air = await airRequest.timeout(_airPatience, onTimeout: () => null);

    final forecast = _parse(
      () => parseForecast(
        city: place ?? City(name: _fallbackName(hourly), lat: lat, lon: lon),
        oneCall: oneCall,
        hourly: hourly,
        air: air,
        fetchedAt: now(),
      ),
    );
    _responses[forecast] = (oneCall: oneCall, hourly: hourly, air: air);
    return forecast;
  }

  /// Keeps [forecast] to open with next time. It must come from [this.forecast].
  Future<void> save(Forecast forecast, {required bool picked}) async {
    final responses = _responses[forecast];
    if (responses == null) return;
    await store.saveForecast((
      city: forecast.city,
      picked: picked,
      oneCall: jsonEncode(responses.oneCall),
      hourly: switch (responses.hourly) {
        final hourly? => jsonEncode(hourly),
        null => null,
      },
      air: switch (responses.air) {
        final air? => jsonEncode(air),
        null => null,
      },
      fetchedAt: forecast.fetchedAt,
    ));
  }

  /// What to open with: the saved forecast unless it is too old, and the city if
  /// the user picked it.
  ({City? picked, Forecast? forecast}) saved() {
    final saved = store.forecast;
    if (saved == null) return (picked: null, forecast: null);

    final now = this.now();
    final age = now.difference(saved.fetchedAt);
    Forecast? forecast;
    // Negative if the phone's clock was changed.
    if (!age.isNegative && age < maxSavedAge) {
      try {
        forecast = parseForecast(
          city: saved.city,
          oneCall: jsonDecode(saved.oneCall) as Json,
          hourly: switch (saved.hourly) {
            final hourly? => jsonDecode(hourly) as Json,
            null => null,
          },
          air: switch (saved.air) {
            final air? => jsonDecode(air) as Json,
            null => null,
          },
          fetchedAt: saved.fetchedAt,
          now: now,
        );
      } on Object catch (e) {
        debugPrint('Could not read the saved forecast: $e');
      }
    }
    return (picked: saved.picked ? saved.city : null, forecast: forecast);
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
