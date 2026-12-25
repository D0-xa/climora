import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/units.dart';

import 'services.dart';

final unitsProvider = NotifierProvider<UnitsNotifier, Units>(UnitsNotifier.new);

class UnitsNotifier extends Notifier<Units> {
  @override
  Units build() => ref.watch(settingsStoreProvider).units;

  void set(Units units) {
    state = units;
    ref.read(settingsStoreProvider).saveUnits(units);
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, ThemeChoice>(
  ThemeNotifier.new,
);

class ThemeNotifier extends Notifier<ThemeChoice> {
  @override
  ThemeChoice build() => ref.watch(settingsStoreProvider).theme;

  void set(ThemeChoice theme) {
    state = theme;
    ref.read(settingsStoreProvider).saveTheme(theme);
  }
}

final clockProvider = NotifierProvider<ClockNotifier, ClockChoice>(
  ClockNotifier.new,
);

class ClockNotifier extends Notifier<ClockChoice> {
  @override
  ClockChoice build() => ref.watch(settingsStoreProvider).clock;

  void set(ClockChoice clock) {
    state = clock;
    ref.read(settingsStoreProvider).saveClock(clock);
  }
}

/// Whether the phone itself shows 14:00 rather than 2 PM.
final deviceClockProvider = NotifierProvider<DeviceClockNotifier, bool>(
  DeviceClockNotifier.new,
);

class DeviceClockNotifier extends Notifier<bool> with WidgetsBindingObserver {
  static bool get _now =>
      WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat;

  @override
  bool build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _now;
  }

  /// It can only be changed in the phone's settings, so outside the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) this.state = _now;
  }
}

final formatProvider = Provider(
  (ref) => WeatherFormat(
    ref.watch(unitsProvider),
    twentyFourHour: switch (ref.watch(clockProvider)) {
      ClockChoice.device => ref.watch(deviceClockProvider),
      ClockChoice.twelveHour => false,
      ClockChoice.twentyFourHour => true,
    },
  ),
);
