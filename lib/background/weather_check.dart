import 'package:flutter/widgets.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/notifications.dart';
import 'package:climora/data/open_weather_api.dart';
import 'package:climora/data/watch_files.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/data/weather_parser.dart';
import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/next_hour.dart';
import 'package:climora/models/units.dart';
import 'package:climora/models/watch.dart';
import 'package:climora/models/weather_alert.dart';

/// Looks for new alerts and coming rain while the app is closed.
///
/// One Call requests are few and shared by everyone, so it makes them sparingly:
/// once an hour, not counting what the app loaded itself, and for rain also in
/// between when the ordinary hourly forecast says there may be some.
class WeatherCheck {
  const WeatherCheck({
    required this.api,
    required this.files,
    required this.location,
    required this.notifications,
    required this.now,
  });

  /// A little under an hour, because checks don't come exactly on time.
  static const _lookEvery = Duration(minutes: 55);

  /// Rain that starts again sooner than this counts as the same shower.
  static const _dryBetweenShowers = Duration(hours: 1);

  /// What is already falling isn't worth a notification if it is over sooner.
  static const _fewestMinutesLeft = 10;

  /// How far the minutes reach. Rain that is known for longer comes from a time
  /// when the phone's clock was wrong.
  static const _longestKnown = Duration(minutes: 61);

  /// Low, because the minutes then tell for sure.
  static const _rainIsPossible = 0.2;

  static const _rainId = 1;

  final OpenWeatherApi api;
  final WatchFiles files;
  final DeviceLocation location;
  final Notifications notifications;
  final DateTime Function() now;

  Future<void> run() async {
    final watch = await files.readWatch();
    if (watch == null) return;

    final now = this.now();
    final wantsRain = watch.choices.rain && !_isNight(now);
    if (!watch.choices.alerts && !wantsRain) return;
    if (!await notifications.areAllowed()) return;

    try {
      final before = await files.readMemory();
      final place = await _place(watch, before);
      if (place == null) return;

      final known = before.place;
      final memory =
          known != null && known.isNear(place.lat, place.lon)
              ? before
              : WatchMemory(place: place);
      if (memory != before) await files.saveMemory(memory);

      final wetUntil = _knownRain(watch, memory, place, now);
      final checkedAt = memory.checkedAt;
      final appJustLooked =
          _isHome(watch, place) && _isWithin(_lookEvery, watch.savedAt, now);
      final isDue = !appJustLooked && !_isWithin(_lookEvery, checkedAt, now);
      // A check at night kept quiet about rain, so the morning looks again.
      final rainIsDue =
          isDue || !appJustLooked && checkedAt != null && _isNight(checkedAt);
      if (isDue && watch.choices.alerts ||
          wantsRain &&
              await _mayRain(place, memory, wetUntil, now, isDue: rainIsDue)) {
        await _check(watch, memory, place, now, wantsRain: wantsRain);
      }
    } on WeatherException catch (e) {
      // The next check is soon enough.
      debugPrint('$e');
    }
  }

  /// By the phone's clock: it is about when its owner sleeps.
  static bool _isNight(DateTime time) => time.hour >= 22 || time.hour < 7;

  /// False for a [time] in the future, after the phone's clock was changed.
  static bool _isWithin(Duration age, DateTime? time, DateTime now) =>
      time != null && !time.isAfter(now) && now.difference(time) < age;

  /// Whether what the app has loaded and shown is about [place].
  static bool _isHome(Watch watch, City place) =>
      watch.place?.isNear(place.lat, place.lon) ?? false;

  /// Where the phone is if it should be followed, or else what the app opens
  /// with.
  Future<City?> _place(Watch watch, WatchMemory memory) async {
    final home = watch.place;
    if (!watch.choices.follow || watch.picked) return home;

    final reading = await location.readInBackground();
    final position = reading.position;
    // The app may have found the phone more recently.
    if (position == null ||
        home != null && !reading.measuredAt!.isAfter(watch.savedAt)) {
      return home;
    }
    for (final known in [home, memory.place].nonNulls) {
      if (known.isNear(position.lat, position.lon)) return known;
    }

    final (:lat, :lon) = position;
    final found =
        (await api.placesAt(lat, lon)).map(parseCity).nonNulls.firstOrNull;
    return found?.copyWith(lat: lat, lon: lon) ??
        City.unnamed(lat: lat, lon: lon);
  }

  /// Whether it is worth asking for the minutes.
  Future<bool> _mayRain(
    City place,
    WatchMemory memory,
    DateTime? wetUntil,
    DateTime now, {
    required bool isDue,
  }) async {
    final WatchMemory(:hasMinutes, :checkedAt) = memory;
    if (!hasMinutes && _isWithin(const Duration(days: 1), checkedAt, now)) {
      return false;
    }
    if (wetUntil != null && now.isBefore(wetUntil)) return false;
    // The hours can look dry while the minutes don't.
    if (isDue) return true;

    return switch (await api.hourly(place.lat, place.lon)) {
      {'list': final List<dynamic> hours} => hours
          .take(2)
          .any(
            (hour) => switch (hour) {
              {'pop': final num pop} => pop >= _rainIsPossible,
              _ => false,
            },
          ),
      _ => false,
    };
  }

  Future<void> _check(
    Watch watch,
    WatchMemory memory,
    City place,
    DateTime now, {
    required bool wantsRain,
  }) async {
    final json = await api.oneCall(place.lat, place.lon);
    final Forecast forecast;
    try {
      forecast = parseForecast(
        city: place,
        oneCall: json,
        hourly: null,
        air: null,
        fetchedAt: now,
      );
    } on Object catch (e) {
      throw WeatherException(WeatherFailure.badData, '${e.runtimeType}');
    }

    final format = WeatherFormat(
      Units.metric,
      twentyFourHour: watch.twentyFourHour,
      texts: lookupAppText(Locale(watch.language)),
    );
    final alerts = forecast.alertsAt(forecast.clock.local(now));
    if (watch.choices.alerts) {
      final known = _knownAlerts(watch, memory, place);
      for (final alert in alerts) {
        // An agency can list the same alert for several days.
        if (known.add(alert.id)) {
          await _showAlert(watch, alert, forecast, format);
        }
      }
    }

    // At night it isn't mentioned, so it is still news in the morning.
    final announced =
        wantsRain
            ? await _checkRain(
              watch,
              _knownRain(watch, memory, place, now),
              forecast,
              format,
            )
            : null;
    await files.saveMemory(
      WatchMemory(
        place: memory.place,
        checkedAt: now,
        hasMinutes: forecast.minutes.isNotEmpty,
        // Only what there is now, so an alert that comes back counts as new.
        alerts: [for (final alert in alerts) alert.id],
        wetUntil: announced ?? memory.wetUntil,
      ),
    );
  }

  /// Until when the user knows about rain, from a notification or the app.
  static DateTime? _knownRain(
    Watch watch,
    WatchMemory memory,
    City place,
    DateTime now,
  ) {
    DateTime? latest;
    for (final time in [
      memory.wetUntil,
      if (_isHome(watch, place)) watch.wetUntil,
    ]) {
      if (time == null || time.isAfter(now.add(_longestKnown))) continue;
      if (latest == null || time.isAfter(latest)) latest = time;
    }
    return latest;
  }

  static Set<String> _knownAlerts(Watch watch, WatchMemory memory, City place) {
    final checkedAt = memory.checkedAt;
    final appWasLater = checkedAt == null || watch.savedAt.isAfter(checkedAt);
    return {
      ...memory.alerts,
      if (appWasLater && _isHome(watch, place)) ...watch.seen,
    };
  }

  Future<void> _showAlert(
    Watch watch,
    WeatherAlert alert,
    Forecast forecast,
    WeatherFormat format,
  ) {
    const longest = 300;
    final now = forecast.clock.local(forecast.fetchedAt);
    final end = format.moment(alert.end, now: now);
    final text = alert.preview;
    final texts = format.texts;

    return notifications.show(
      // Any number that differs from the others. Not the hash code, which Dart
      // may calculate differently next time.
      id: 2 + alert.id.codeUnits.fold(7, (sum, c) => (sum * 31 + c) % 1000000),
      title: '${alert.event} • ${texts.city(forecast.city)}',
      body: [
        if (text.isNotEmpty)
          text.length > longest ? '${text.substring(0, longest)}…' : text,
        alert.isInForce(now)
            ? texts.inForceUntil(end)
            : texts.fromUntil(format.moment(alert.start, now: now), end),
      ].join('\n'),
      target: NotificationTarget(
        channel: NotificationChannel.alerts,
        place: forecast.city,
        picked: watch.picked,
      ),
      channel: texts.channel(NotificationChannel.alerts),
      lifetime: alert.end.difference(now),
    );
  }

  /// Announces rain or snow that the user doesn't know about, as [wetUntil]
  /// tells. Returns until when they do now, by the phone's clock, or null if
  /// nothing changed.
  Future<DateTime?> _checkRain(
    Watch watch,
    DateTime? wetUntil,
    Forecast forecast,
    WeatherFormat format,
  ) async {
    var next = forecast.nextHourAt(Duration.zero);
    if (next == null) return null;

    final now = forecast.fetchedAt;
    final end = next.endAfter(now);
    final start = now.add(Duration(minutes: next.startsIn));
    final isKnown =
        wetUntil != null && !start.isAfter(wetUntil.add(_dryBetweenShowers));
    if (isKnown) return end.isAfter(wetUntil) ? end : null;

    // Checks come too rarely to always catch rain before it starts.
    if (next.startsIn == 0 &&
        (next.stopsIn ?? next.minutes.length) < _fewestMinutesLeft) {
      next = next.afterBreak;
      if (next == null) return null;
    }

    String timeIn(int minutes) =>
        format.time(forecast.clock.local(now.add(Duration(minutes: minutes))));
    final texts = format.texts;
    final NextHour(:startsIn, :stopsIn, :returnsIn) = next;
    final isFalling = startsIn == 0;
    final title =
        isFalling
            ? texts.rainOrSnow(next)
            : texts.nextHour(next, roughly: true);
    await notifications.show(
      id: _rainId,
      title: '$title • ${texts.city(forecast.city)}',
      body: [
        switch (stopsIn) {
          null when isFalling => texts.nextHour(next),
          null => texts.rainFrom(timeIn(startsIn)),
          _ when isFalling => texts.untilTime(timeIn(stopsIn)),
          _ => texts.rainFromUntil(timeIn(startsIn), timeIn(stopsIn)),
        },
        if (returnsIn != null) texts.rainAgainFrom(timeIn(returnsIn)),
      ].join('\n'),
      target: NotificationTarget(
        channel: NotificationChannel.rain,
        place: forecast.city,
        picked: watch.picked,
      ),
      channel: texts.channel(NotificationChannel.rain),
      lifetime: end.difference(now),
    );
    return end;
  }
}
