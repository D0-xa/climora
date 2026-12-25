import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/data/weather_exception.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';

import 'location.dart';
import 'services.dart';

@immutable
class ForecastState {
  const ForecastState({
    this.forecast,
    this.city,
    this.isLoading = false,
    this.failure,
    this.needsLocation = false,
  });

  /// What is on screen. Kept while loading and after a failure, so there is
  /// something to look at.
  final Forecast? forecast;

  /// The city the user picked, or null when following the device.
  final City? city;

  /// Whether to show a spinner. A pull to refresh has its own.
  final bool isLoading;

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

  /// Identifies the latest request, so a slow older one can't replace it.
  int _latest = 0;

  @override
  ForecastState build() {
    // A notifier can't change its own state while it is being built.
    Future.microtask(() {
      if (ref.mounted) showDeviceLocation();
    });
    return const ForecastState(isLoading: true);
  }

  /// Set [ask] when the user has just asked to be located.
  Future<void> showDeviceLocation({bool ask = false}) => _load(null, ask: ask);

  Future<void> show(City city) => _load(city);

  /// Reloads the place on screen. Does nothing if its weather is still fresh.
  ///
  /// Set [retrying] when nothing is on screen yet, to show the spinner.
  Future<void> refresh({bool retrying = false}) =>
      _load(state.city, showSpinner: retrying);

  /// How long a quiet retry may take before it shows a spinner. Without a
  /// connection it fails sooner, so the offline message stays still.
  static const quietTime = Duration(milliseconds: 300);

  /// Tries again after a lost connection, without changing the screen unless
  /// the connection seems to be back.
  ///
  /// Reuses the last position, because asking for it again could bring up the
  /// location dialog on every attempt.
  Future<void> retryQuietly() async {
    if (state.isLoading || state.failure != WeatherFailure.offline) return;
    final attempt = _load(state.city, quietly: true);
    final request = _latest;
    final spinner = Timer(quietTime, () {
      if (!ref.mounted || request != _latest) return;
      // Still offline as far as we know, which keeps the retries going.
      state = ForecastState(
        forecast: state.forecast,
        city: state.city,
        isLoading: true,
        failure: state.failure,
      );
    });
    await attempt;
    spinner.cancel();
  }

  Future<void> _load(
    City? city, {
    bool ask = false,
    bool showSpinner = true,
    bool quietly = false,
  }) async {
    final request = ++_latest;
    bool isStale() => !ref.mounted || request != _latest;

    final before = state;
    if (!quietly) {
      state = ForecastState(
        forecast: before.forecast,
        city: before.city,
        isLoading: showSpinner,
      );
    }

    final position = switch (city) {
      City(:final lat, :final lon) => (lat: lat, lon: lon),
      null when quietly => ref.read(locationProvider).position,
      null => await ref.read(locationProvider.notifier).locate(ask: ask),
    };
    if (isStale()) return;

    if (position == null) {
      state = ForecastState(
        forecast: before.forecast,
        city: before.forecast == null ? null : before.city,
        needsLocation: before.forecast == null,
      );
      return;
    }

    final shown = before.forecast;
    if (shown != null &&
        _isFresh(shown) &&
        (city == null || shown.city.isSamePlace(city)) &&
        shown.city.isNear(position.lat, position.lon)) {
      state = ForecastState(forecast: shown, city: city);
      return;
    }

    try {
      final forecast = await ref
          .read(weatherRepositoryProvider)
          .forecast(lat: position.lat, lon: position.lon, city: city);
      if (isStale()) return;
      state = ForecastState(forecast: forecast, city: city);
    } on WeatherException catch (e) {
      debugPrint('$e');
      if (isStale()) return;
      state = ForecastState(
        forecast: before.forecast,
        // With nothing else to go back to, trying again means this city.
        city: before.forecast == null ? city : before.city,
        failure: e.failure,
      );
    }
  }

  /// A new hour also counts as stale, because the first hour is labelled "Now".
  bool _isFresh(Forecast forecast) {
    final now = ref.read(nowProvider)();
    return now.difference(forecast.fetchedAt) < maxAge &&
        now.hour == forecast.fetchedAt.hour;
  }
}
