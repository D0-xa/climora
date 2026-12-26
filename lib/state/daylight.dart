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
    return (isNight: _isNight, isLive: false);
  }

  bool get _isNight {
    final now = ref.read(nowProvider)();
    final forecast = ref.read(forecastProvider).forecast;
    // Without a place, all there is to go by is the time on the phone.
    if (forecast == null) return now.hour < 6 || now.hour >= 18;
    return forecast.isNightAt(forecast.clock.local(now));
  }

  void _update({required bool isLive}) {
    final isNight = _isNight;
    if (isNight != state.isNight) state = (isNight: isNight, isLive: isLive);
  }

  /// The timer stands still while the phone sleeps.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _update(isLive: false);
  }
}
