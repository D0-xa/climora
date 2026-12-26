import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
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

final languageChoiceProvider =
    NotifierProvider<LanguageChoiceNotifier, AppLanguage>(
      LanguageChoiceNotifier.new,
    );

class LanguageChoiceNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => ref.watch(settingsStoreProvider).language;

  void set(AppLanguage language) {
    state = language;
    ref.read(settingsStoreProvider).saveLanguage(language);
  }
}

/// The first of the phone's languages that the app has, or else English.
final deviceLanguageProvider = NotifierProvider<DeviceLanguageNotifier, Locale>(
  DeviceLanguageNotifier.new,
);

class DeviceLanguageNotifier extends Notifier<Locale>
    with WidgetsBindingObserver {
  static Locale _match(List<Locale>? locales) =>
      basicLocaleListResolution(locales, AppText.supportedLocales);

  @override
  Locale build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _match(WidgetsBinding.instance.platformDispatcher.locales);
  }

  @override
  void didChangeLocales(List<Locale>? locales) => state = _match(locales);
}

/// Everything the app says, in the language to say it in. Widgets can also use
/// `context.texts`.
final textsProvider = Provider(
  (ref) => lookupAppText(switch (ref.watch(languageChoiceProvider).code) {
    final code? => Locale(code),
    null => ref.watch(deviceLanguageProvider),
  }),
);

final formatProvider = Provider(
  (ref) => WeatherFormat(
    ref.watch(unitsProvider),
    texts: ref.watch(textsProvider),
    twentyFourHour: switch (ref.watch(clockProvider)) {
      ClockChoice.device => ref.watch(deviceClockProvider),
      ClockChoice.twelveHour => false,
      ClockChoice.twentyFourHour => true,
    },
  ),
);
