import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'forecast.dart';
import 'services.dart';

typedef Daylight =
    ({
      bool isNight,

      /// Whether the sun has just gone up or down with the app open, rather than
      /// another place having come on screen.
      bool isLive,
    });

/// Whether it is night at the place on screen, which decides between the light and
/// the dark theme.
///
/// The forecast has the sun times of the days ahead, so this needs no refresh and
/// no connection to change on time.
final daylightProvider = NotifierProvider<DaylightNotifier, Daylight>(
  DaylightNotifier.new,
);

class DaylightNotifier extends Notifier<Daylight> with WidgetsBindingObserver {
  @override
  Daylight build() {
    // The old weather stays while another place loads, and so does its theme.
    ref.watch(forecastProvider.select((state) => state.forecast));

    final timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _update(isLive: true),
    );
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      timer.cancel();
      WidgetsBinding.instance.removeObserver(this);
    });
    _matchLaunch();
    return (isNight: _isNight ?? _isPhoneDark, isLive: false);
  }

  /// Null without a place.
  bool? get _isNight {
    final forecast = ref.read(forecastProvider).forecast;
    return forecast?.isNightAt(forecast.clock.local(ref.read(nowProvider)()));
  }

  static bool get _isPhoneDark =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
      Brightness.dark;

  /// Without a place it goes back to following the phone. Until then, Android
  /// reports the mode of the app as the phone's.
  void _matchLaunch() => unawaited(ref.read(launchThemeProvider)(_isNight));

  void _update({required bool isLive}) {
    final isNight = _isNight ?? _isPhoneDark;
    if (isNight == state.isNight) return;
    state = (isNight: isNight, isLive: isLive);
    _matchLaunch();
  }

  /// The timer stands still while the phone sleeps.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _update(isLive: false);
  }

  @override
  void didChangePlatformBrightness() => _update(isLive: false);
}
