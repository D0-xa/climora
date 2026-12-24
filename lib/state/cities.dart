import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'forecast.dart';
import 'location.dart';
import 'services.dart';

final savedCitiesProvider = NotifierProvider<SavedCitiesNotifier, List<City>>(
  SavedCitiesNotifier.new,
);

class SavedCitiesNotifier extends Notifier<List<City>> {
  @override
  List<City> build() => ref.watch(settingsStoreProvider).cities;

  void add(City city) {
    if (!state.any(city.isSamePlace)) _set([...state, city]);
  }

  /// Puts a city back where it was, to undo [remove].
  void restore(City city, int index) {
    if (state.any(city.isSamePlace)) return;
    _set([...state]..insert(index.clamp(0, state.length), city));
  }

  void remove(City city) =>
      _set([
        for (final saved in state)
          if (saved != city) saved,
      ]);

  void _set(List<City> cities) {
    state = cities;
    ref.read(settingsStoreProvider).saveCities(cities);
  }
}

/// A city's current weather for the search list, kept for 10 minutes so that
/// reopening the list doesn't fetch it again.
///
/// Each city loads on its own, so one failing leaves the others alone.
final cityWeatherProvider = FutureProvider.autoDispose
    .family<CityWeather, City>((ref, city) async {
      final weather = await ref
          .watch(weatherRepositoryProvider)
          .cityWeather(city);
      if (ref.mounted) {
        final link = ref.keepAlive();
        final expiry = Timer(ForecastNotifier.maxAge, link.close);
        ref.onDispose(expiry.cancel);
      }
      return weather;
    });

/// The place the device is at, or null if it was never located.
final deviceCityProvider = FutureProvider.autoDispose<City?>((ref) async {
  final position = ref.watch(locationProvider.select((s) => s.position));
  if (position == null) return null;

  // The main screen often shows the same place, so its name is already known.
  final shown = ref.read(forecastProvider).forecast?.city;
  if (shown != null && shown.isNear(position.lat, position.lon)) return shown;

  final city = await ref
      .watch(weatherRepositoryProvider)
      .cityAt(position.lat, position.lon);
  return city ??
      City(name: 'Current location', lat: position.lat, lon: position.lon);
});

/// How long to wait for typing to stop before searching.
const searchDelay = Duration(milliseconds: 300);

/// Places matching what was typed. Typing more replaces this provider before
/// the delay is up, so only the final text is sent to the API.
final citySearchProvider = FutureProvider.autoDispose
    .family<List<City>, String>((ref, text) async {
      await Future<void>.delayed(searchDelay);
      if (!ref.mounted) return const [];
      return ref.watch(weatherRepositoryProvider).search(text);
    });
