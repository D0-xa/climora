import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'forecast.dart';
import 'location.dart';
import 'services.dart';
import 'settings.dart';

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

  void remove(City city) => _set([
    for (final saved in state)
      if (saved != city) saved,
  ]);

  bool _isNaming = false;

  /// Looks up what cities are called in the app's other languages, if they were
  /// saved before the app kept that.
  Future<void> addNames() async {
    if (_isNaming || ref.read(textsProvider).localeName == 'en') return;
    _isNaming = true;
    final repository = ref.read(weatherRepositoryProvider);
    await Future.wait([
      for (final city in state)
        if (city.names == null)
          repository.namesOf(city).then((names) {
            if (names == null || !ref.mounted) return;
            _set([
              for (final saved in state)
                saved == city ? saved.copyWith(names: names) : saved,
            ]);
          }),
    ]);
    _isNaming = false;
  }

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
    .family<CityWeather, City>((ref, city) {
      // The main screen may have loaded it already.
      final recent = ref.read(forecastProvider.notifier).recent(city);
      if (recent != null) {
        return CityWeather(
          city: city,
          temp: recent.current.temp,
          sky: recent.current.sky,
        );
      }
      return _keep(ref, ref.watch(weatherRepositoryProvider).cityWeather(city));
    });

/// Keeps the answer to [request] for 10 minutes, also if the list closes before
/// it is there. A failure isn't kept.
Future<T> _keep<T>(Ref ref, Future<T> request) async {
  final link = ref.keepAlive();
  try {
    final answer = await request;
    if (ref.mounted) {
      final expiry = Timer(ForecastNotifier.maxAge, link.close);
      ref.onDispose(expiry.cancel);
    }
    return answer;
  } on Object {
    link.close();
    rethrow;
  }
}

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
  return city ?? City.unnamed(lat: position.lat, lon: position.lon);
});

/// How long to wait for typing to stop before searching.
const searchDelay = Duration(milliseconds: 300);

/// Places matching what was typed. Typing more replaces this provider before
/// the delay is up, so only the final text is sent to the API.
/// Results are kept, for when someone goes back to what they typed before.
final citySearchProvider = FutureProvider.autoDispose
    .family<List<City>, String>((ref, text) async {
      await Future<void>.delayed(searchDelay);
      if (!ref.mounted) return const [];
      return _keep(ref, ref.watch(weatherRepositoryProvider).search(text));
    });
