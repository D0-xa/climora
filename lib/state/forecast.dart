import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/data/settings_store.dart' show Coordinates;
import 'package:climora/data/weather_exception.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'location.dart';
import 'notifications.dart';
import 'services.dart';
import 'settings.dart';

@immutable
class ForecastState {
  const ForecastState({
    this.forecast,
    this.city,
    this.isLoading = false,
    this.isUpdating = false,
    this.next,
    this.failure,
    this.needsLocation = false,
  });

  /// What is on screen. Kept while loading and after a failure, so there is
  /// something to look at.
  final Forecast? forecast;

  /// The city the user picked, or null when following the device.
  final City? city;

  /// Whether to show that something is loading. A pull to refresh has its own way.
  final bool isLoading;

  /// Whether newer weather for the place on screen is on its way.
  final bool isUpdating;

  /// The city that is loading, if it is not the device's.
  final City? next;

  /// Why the last attempt failed.
  final WeatherFailure? failure;

  /// Whether nothing can be shown because the device was never located.
  final bool needsLocation;
}

/// The weather on the main screen.
final forecastProvider = NotifierProvider<ForecastNotifier, ForecastState>(
  ForecastNotifier.new,
);

class ForecastNotifier extends Notifier<ForecastState> {
  /// OpenWeather updates its data this often.
  static const maxAge = Duration(minutes: 10);

  /// How long finding the device may take before the weather where it was last
  /// seen is loaded instead.
  static const patience = Duration(seconds: 1);

  /// How long a quiet attempt may take before it shows a spinner, if there is
  /// nothing else to look at. Without a connection it fails sooner, so the
  /// offline message stays still.
  static const quietTime = Duration(milliseconds: 300);

  /// Identifies the latest request, so a slow older one can't replace it.
  int _latest = 0;

  /// The request being waited for, if any.
  int? _running;

  /// The last thing that was started, for [settled].
  Future<void>? _busy;

  /// What was loaded lately, so that going back to a place doesn't load it again.
  /// Whether it was picked matters because a picked city can be next to the
  /// device, under another name.
  final _recent = <({Forecast forecast, bool picked})>[];

  /// Opens with the last forecast, if it was saved recently enough.
  @override
  ForecastState build() {
    ref.listen(textsProvider, (_, _) => _addNames());
    final saved = ref.read(weatherRepositoryProvider).saved();
    if (saved.forecast case final forecast?) {
      _recent.add((forecast: forecast, picked: saved.picked != null));
    }
    // A notifier can't change its own state while it is being built.
    _busy = Future.microtask(() async {
      if (ref.mounted) await _open(saved.picked);
    });
    return ForecastState(
      forecast: saved.forecast,
      city: saved.picked,
      isLoading: saved.forecast == null,
    );
  }

  /// A [picked] city is only saved while the device can't be located, so being
  /// able to again goes first.
  Future<void> _open(City? picked) async {
    final quietly = state.forecast != null;
    if (picked != null) {
      final request = ++_latest;
      await ref.read(locationProvider.notifier).locate();
      if (!ref.mounted || request != _latest) return;
      if (ref.read(locationProvider).isLive) picked = null;
    }
    await _load(picked, quietly: quietly);
  }

  /// Waits until nothing is loading any more.
  Future<void> settled() async {
    Future<void>? waited;
    while (waited != _busy) {
      waited = _busy;
      await waited;
    }
  }

  /// Set [ask] when the user has just asked to be located.
  Future<void> showDeviceLocation({bool ask = false}) => _load(null, ask: ask);

  Future<void> show(City city) => _load(city);

  /// Reloads the place on screen, and returns whether there was no need to
  /// because its weather is still fresh.
  ///
  /// Set [retrying] when nothing is on screen yet, to show that it is loading.
  Future<bool> refresh({bool retrying = false}) =>
      _load(state.city, showLoading: retrying);

  /// Reloads when the user comes back to the app, if there is a need to.
  Future<void> refreshOnReturn() async {
    if (_running != null) return;
    await _spinIfSlow(_load(state.city, quietly: true));
  }

  /// Tries again after a lost connection, without changing the screen unless
  /// the connection seems to be back.
  Future<void> retryQuietly() async {
    if (_running != null || state.failure != WeatherFailure.offline) return;
    // Looking for the device each time would drain the battery, so that waits
    // until something has loaded.
    await _spinIfSlow(_load(state.city, quietly: true, locate: false));
    if (!ref.mounted || state.failure != null || state.city != null) return;
    if (_running == null) await _load(null, quietly: true);
  }

  Future<void> _spinIfSlow(Future<void> attempt) async {
    final request = _latest;
    final spinner = Timer(quietTime, () {
      if (!ref.mounted || request != _latest || state.forecast != null) return;
      // Still failing as far as we know, which keeps the retries going.
      state = ForecastState(
        city: state.city,
        isLoading: true,
        next: state.city,
        failure: state.failure,
        needsLocation: state.needsLocation,
      );
    });
    await attempt;
    spinner.cancel();
  }

  bool _isStale(int request) => !ref.mounted || request != _latest;

  /// Loads [city], or wherever the device is. Returns whether the weather on
  /// screen was already right.
  ///
  /// With [quietly], nothing changes until there is an answer. Without [locate],
  /// the device's last position is used.
  Future<bool> _load(
    City? city, {
    bool ask = false,
    bool showLoading = true,
    bool quietly = false,
    bool locate = true,
  }) {
    final load = _start(
      city,
      ask: ask,
      showLoading: showLoading,
      quietly: quietly,
      locate: locate,
    );
    _busy = load;
    return load;
  }

  Future<bool> _start(
    City? city, {
    required bool ask,
    required bool showLoading,
    required bool quietly,
    required bool locate,
  }) async {
    final request = _running = ++_latest;
    final before = state;
    if (!quietly) {
      state = ForecastState(
        forecast: before.forecast,
        city: before.city,
        isLoading: showLoading,
        next: city,
      );
    }

    try {
      if (city != null) {
        final position = (lat: city.lat, lon: city.lon);
        return await _show(position, city, before, request);
      }

      final last = ref.read(locationProvider).position;
      if (!locate && last != null) {
        return await _show(last, null, before, request);
      }

      final locating = ref.read(locationProvider.notifier).locate(ask: ask);
      final position =
          // While being asked for permission, the user expects to be located.
          last == null || ask
              ? await locating
              : await locating.timeout(patience, onTimeout: () => last);
      if (_isStale(request)) return false;

      if (position == null) {
        state = ForecastState(
          forecast: before.forecast,
          city: before.forecast == null ? null : before.city,
          needsLocation: before.forecast == null,
        );
        return false;
      }

      final wasFresh = await _show(position, null, before, request);
      unawaited(_follow(locating, request));
      return wasFresh;
    } finally {
      if (_running == request) _running = null;
    }
  }

  /// Corrects the weather if the device turns out to have moved, once a slow
  /// [locating] is done.
  Future<void> _follow(Future<Coordinates?> locating, int request) async {
    final found = await locating;
    if (_isStale(request) || found == null) return;
    // Then another place is on screen, and this would only fail again.
    if (state.failure != null) return;
    final shown = state.forecast;
    if (shown == null || shown.city.isNear(found.lat, found.lon)) return;
    await _show(found, null, state, request);
  }

  /// Weather for [city], or for the device if null, that is still fresh.
  Forecast? _recentAt(Coordinates position, City? city) {
    for (final (:forecast, :picked) in _recent.reversed) {
      if (forecast.city.isNear(position.lat, position.lon) &&
          (city == null ? !picked : forecast.city.isSamePlace(city)) &&
          _isFresh(forecast)) {
        return forecast;
      }
    }
    return null;
  }

  /// The weather in [city], if it was loaded lately.
  Forecast? recent(City city) =>
      _recentAt((lat: city.lat, lon: city.lon), city);

  /// Shows the weather at [position], and returns whether it already was.
  Future<bool> _show(
    Coordinates position,
    City? city,
    ForecastState before,
    int request,
  ) async {
    final shown = before.forecast;
    if (shown != null &&
        _isFresh(shown) &&
        (city == null || shown.city.isSamePlace(city)) &&
        shown.city.isNear(position.lat, position.lon)) {
      state = ForecastState(forecast: shown, city: city);
      unawaited(_addNames());
      return true;
    }

    // The device is usually still where it was, so its name is already known.
    // Without a country it may be a stand-in for a name that failed to load.
    final known =
        shown != null &&
                shown.city.country != null &&
                shown.city.isNear(position.lat, position.lon)
            ? shown.city
            : null;

    final recent = _recentAt(position, city);

    // Not for quiet retries, which would say so every few seconds.
    if (recent == null &&
        shown != null &&
        !state.isLoading &&
        state.failure == null) {
      state = ForecastState(
        forecast: shown,
        city: before.city,
        isUpdating: true,
      );
    }

    final repository = ref.read(weatherRepositoryProvider);
    try {
      final forecast =
          recent ??
          await repository.forecast(
            lat: position.lat,
            lon: position.lon,
            city: city ?? known,
          );
      if (!ref.mounted) return false;
      // Also if the user has moved on, because they may come back.
      if (recent == null) {
        _recent
          ..removeWhere((old) => !_isFresh(old.forecast))
          ..add((forecast: forecast, picked: city != null));
      }
      if (_isStale(request)) return false;
      state = ForecastState(forecast: forecast, city: city);

      // The app opens where the device is. It only opens with a picked city if
      // the device can't be located.
      if (city == null || ref.read(locationProvider).problem != null) {
        unawaited(_save(forecast, picked: city != null));
      }
      unawaited(_addNames());
    } on WeatherException catch (e) {
      debugPrint('$e');
      if (_isStale(request)) return false;
      state = ForecastState(
        forecast: before.forecast,
        // With nothing else to go back to, trying again means this city.
        city: before.forecast == null ? city : before.city,
        failure: e.failure,
      );
    }
    return false;
  }

  Future<void> _save(Forecast forecast, {required bool picked}) async {
    await ref.read(weatherRepositoryProvider).save(forecast, picked: picked);
    // The background check looks at the place the app opens with.
    if (ref.mounted) {
      await ref.read(notificationChoicesProvider.notifier).sync();
    }
  }

  /// Looks up what the city on screen is called in the app's language, if it was
  /// saved before the app kept that.
  Future<void> _addNames() async {
    final shown = state.forecast;
    if (shown == null ||
        shown.city.names != null ||
        ref.read(textsProvider).localeName == 'en') {
      return;
    }
    final repository = ref.read(weatherRepositoryProvider);
    final names = await repository.namesOf(shown.city);
    if (names == null || !ref.mounted) return;
    final now = state;
    if (!identical(now.forecast, shown)) return;

    final city = shown.city.copyWith(names: names);
    final renamed = repository.rename(shown, city);
    state = ForecastState(
      forecast: renamed,
      city: now.city == city ? city : now.city,
      isLoading: now.isLoading,
      next: now.next,
      failure: now.failure,
      needsLocation: now.needsLocation,
      isUpdating: now.isUpdating,
    );
    final saved = ref.read(settingsStoreProvider).forecast;
    if (saved?.city == city) await _save(renamed, picked: saved!.picked);
  }

  /// A new hour also counts as stale, because the first hour is labelled "Now".
  bool _isFresh(Forecast forecast) {
    final now = ref.read(nowProvider)();
    final age = now.difference(forecast.fetchedAt);
    // Negative if the phone's clock was changed.
    return !age.isNegative &&
        age < maxAge &&
        forecast.clock.local(now).hour ==
            forecast.clock.local(forecast.fetchedAt).hour;
  }
}
