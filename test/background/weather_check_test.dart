import 'package:flutter_test/flutter_test.dart';

import 'package:climora/background/weather_check.dart';
import 'package:climora/data/notifications.dart';
import 'package:climora/data/open_weather_api.dart' show Json;
import 'package:climora/models/city.dart';
import 'package:climora/models/watch.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';

const _london = City(name: 'London', lat: 51.5, lon: -0.12, country: 'GB');

/// What the phone does by itself while the app is closed.
void main() {
  late FakeOpenWeather weather;
  late FakeNotifications notifications;
  late FakeWatchFiles files;
  late FakeLocation location;
  late DateTime now;

  setUp(() {
    now = testNow;
    weather = FakeOpenWeather();
    notifications = FakeNotifications()..allowed = true;
    files = FakeWatchFiles();
    location = FakeLocation(() => now);
  });

  void watch({
    bool alerts = false,
    bool rain = false,
    bool follow = false,
    bool picked = false,
    City? place = _london,
    List<String> seen = const [],
    DateTime? savedAt,
    DateTime? wetUntil,
    String language = 'en',
  }) =>
      files.watch = Watch(
        choices: (alerts: alerts, rain: rain, follow: follow),
        twentyFourHour: true,
        language: language,
        savedAt: savedAt ?? now.subtract(const Duration(hours: 1)),
        place: place,
        picked: picked,
        seen: seen,
        wetUntil: wetUntil,
      );

  /// Runs the check this long after the last one.
  Future<void> check([Duration later = Duration.zero]) async {
    now = now.add(later);
    await WeatherCheck(
      api: weather.api,
      files: files,
      location: location,
      notifications: notifications,
      now: () => now,
    ).run();
  }

  Json alert(String event, {int hours = 6, String? text}) => {
    ...alertJson(
      event: event,
      start: testNow,
      end: testNow.add(Duration(hours: hours)),
    ),
    if (text != null) 'description': text,
  };

  /// Dry minutes, then rain for a while, then dry again.
  List<num> rainIn(int minutes, {int lasting = 20}) => [
    for (var i = 0; i < 60; i++)
      i >= minutes && i < minutes + lasting ? 1.0 : 0,
  ];

  void forecast({List<num>? minutes, List<Json> alerts = const []}) =>
      weather.oneCall =
          (_) => oneCallJson(now: now, minutes: minutes, alerts: alerts);

  int oneCalls() => weather.paths.where((p) => p.contains('onecall')).length;
  List<String> titles() => [for (final n in notifications.shown) n.title];

  const halfHour = Duration(minutes: 30);
  const hour = Duration(hours: 1);

  group('alerts', () {
    test('each new one is shown once, however often it is checked', () async {
      watch(alerts: true);
      forecast(alerts: [alert('Heavy rain', text: 'Roads  may\nflood.')]);
      await check();
      final shown = notifications.shown.single;
      expect(shown.title, 'Heavy rain • London');
      expect(shown.body, 'Roads may flood.\nIn force until 20:20');
      expect(shown.target.channel, NotificationChannel.alerts);
      expect(shown.target.place, _london);

      await check(hour);
      forecast(alerts: [alert('Heavy rain', hours: 9), alert('Wind')]);
      await check(hour);
      expect(titles(), ['Heavy rain • London', 'Wind • London']);
      expect(
        notifications.shown.map((n) => n.id).toSet(),
        hasLength(2),
        reason: 'one must not replace the other',
      );
    });

    test('speak the language of the app', () async {
      watch(
        alerts: true,
        rain: true,
        language: 'fr',
        place: _london.copyWith(names: const {'fr': 'Londres'}),
      );
      forecast(minutes: rainIn(20), alerts: [alert('Heavy rain')]);
      await check();
      final [warning, rain] = notifications.shown;
      // The agency's own words stay as they are.
      expect(warning.title, 'Heavy rain • Londres');
      expect(warning.body, endsWith("En vigueur jusqu'à 20:20"));
      expect(rain.title, 'Pluie faible dans environ 20 min • Londres');
      expect(rain.body, "D'environ 14:40 à 15:00");
    });

    test('one that comes back later is new again', () async {
      watch(alerts: true);
      forecast(alerts: [alert('Dust')]);
      await check();
      forecast();
      await check(hour);
      forecast(alerts: [alert('Dust', hours: 24)]);
      await check(hour);
      expect(titles(), hasLength(2));
    });

    test('one that the app has shown is not news', () async {
      watch(alerts: true, seen: const ['Dust|Met Office']);
      forecast(alerts: [alert('Dust')]);
      expect(alert('Dust')['sender_name'], 'Met Office');
      await check();
      await check(hour);
      expect(titles(), isEmpty);
    });

    test('are fetched once an hour', () async {
      watch(alerts: true);
      await check();
      for (var i = 0; i < 4; i++) {
        await check(halfHour);
      }
      expect(oneCalls(), 3);
      expect(weather.paths.toSet(), {'/data/3.0/onecall'});
    });

    test('are not fetched again right after the app did', () async {
      watch(alerts: true, savedAt: now);
      forecast(alerts: [alert('Wind')]);
      await check(halfHour);
      expect(weather.requests, isEmpty);
      await check(halfHour);
      expect(titles(), ['Wind • London']);

      // The phone's clock was wrong when the app loaded them.
      files.memory = const WatchMemory();
      watch(alerts: true, savedAt: now.add(const Duration(days: 1)));
      await check();
      expect(oneCalls(), 2);
    });
  });

  group('rain', () {
    test('is announced once per shower', () async {
      watch(rain: true);
      forecast(minutes: rainIn(25));
      await check();
      final shown = notifications.shown.single;
      expect(shown.title, 'Light rain starting in about 25 min • London');
      expect(shown.body, 'From about 14:45 until 15:05');
      expect(shown.target.channel, NotificationChannel.rain);

      // Known, so there is nothing to ask for.
      await check(halfHour);
      expect(oneCalls(), 1);
      // Back after a short break.
      forecast(minutes: rainIn(20));
      await check(halfHour);
      expect(titles(), hasLength(1));

      forecast(minutes: rainIn(10));
      await check(const Duration(hours: 3));
      expect(titles(), hasLength(2));
    });

    test('is announced late if no check came before it', () async {
      watch(rain: true);
      forecast(minutes: rainIn(0));
      await check();
      expect(notifications.shown.single.title, 'Light rain • London');
      expect(notifications.shown.single.body, 'Until 14:40');

      // It goes on, which is no news.
      forecast(minutes: rainIn(0, lasting: 60));
      await check(halfHour);
      await check(hour);
      expect(titles(), hasLength(1));

      await check(const Duration(hours: 3));
      expect(
        notifications.shown.last.body,
        'Light rain for at least the next hour',
      );
    });

    test('is not announced when it is nearly over', () async {
      watch(rain: true);
      forecast(minutes: rainIn(0, lasting: 9));
      await check();
      expect(titles(), isEmpty);
    });

    test('that comes back is mentioned too', () async {
      watch(rain: true);
      forecast(
        minutes: [
          for (var i = 0; i < 60; i++) i < 20 || i >= 28 && i < 50 ? 1 : 0,
        ],
      );
      await check();
      final shown = notifications.shown.single;
      expect(shown.title, 'Light rain • London');
      expect(shown.body, 'Until 14:40\nAgain from about 14:48');
      expect(files.memory.wetUntil, now.add(const Duration(minutes: 50)));
    });

    test(
      'that comes back is announced if this shower is nearly over',
      () async {
        watch(rain: true);
        forecast(
          minutes: [
            for (var i = 0; i < 60; i++)
              if (i < 5) 1 else if (i >= 15) 8 else 0,
          ],
        );
        await check();
        final shown = notifications.shown.single;
        expect(shown.title, 'Heavy rain starting in about 15 min • London');
        expect(shown.body, 'From about 14:35');
      },
    );

    test('is not known for days because the clock was wrong', () async {
      final wrong = testNow.add(const Duration(days: 1));
      watch(rain: true, savedAt: wrong, wetUntil: wrong);
      files.memory = WatchMemory(place: _london, wetUntil: wrong);
      forecast(minutes: rainIn(0));
      await check();
      expect(titles(), ['Light rain • London']);
    });

    test('that a check kept quiet about at night is news at seven', () async {
      now = DateTime.utc(2026, 12, 25, 6, 50);
      watch(alerts: true, rain: true);
      weather.hourly = (_) => hourlyJson(hour: {'pop': 0.1});
      forecast(minutes: rainIn(0, lasting: 60));
      await check();
      expect(titles(), isEmpty);
      await check(halfHour);
      expect(titles(), ['Light rain • London']);
      // Only the first check of the morning looks early.
      await check(halfHour);
      expect(oneCalls(), 2);
    });

    test('that the app has shown is not news, but later rain is', () async {
      watch(rain: true, wetUntil: testNow.add(halfHour));
      forecast(minutes: rainIn(0));
      await check();
      await check(hour);
      expect(titles(), isEmpty);
      await check(const Duration(hours: 2));
      expect(titles(), hasLength(1));
    });

    test('that the app has shown elsewhere is news here', () async {
      location
        ..alwaysAllowed = true
        ..reading = (position: (lat: 9.06, lon: 7.49), problem: null);
      weather.reverse = (_) => [placeJson('Abuja', country: 'NG')];
      watch(rain: true, follow: true, wetUntil: testNow.add(hour * 3));
      forecast(minutes: rainIn(0));
      await check(hour);
      expect(titles(), ['Light rain • Abuja']);
    });

    test('at night or while it is off is still news later', () async {
      forecast(minutes: rainIn(0, lasting: 60));
      watch(alerts: true);
      await check();
      watch(alerts: true, rain: true);
      await check(hour);
      expect(titles(), ['Light rain • London']);

      files.memory = const WatchMemory();
      now = DateTime.utc(2026, 12, 25, 5, 30);
      await check();
      await check(hour);
      expect(titles(), hasLength(1));
      await check(hour);
      expect(titles(), hasLength(2));
    });

    test('waits until the morning', () async {
      now = DateTime.utc(2026, 12, 24, 22);
      watch(rain: true);
      forecast(minutes: rainIn(25));
      await check();
      now = DateTime.utc(2026, 12, 25, 6, 50);
      await check();
      expect(weather.requests, isEmpty);

      // The alerts see the rain at night, which must not use it up.
      watch(alerts: true, rain: true);
      await check();
      expect(oneCalls(), 1);
      expect(titles(), isEmpty);
      forecast(minutes: rainIn(12));
      await check(const Duration(minutes: 13));
      expect(titles(), ['Light rain starting in about 12 min • London']);
    });

    test('is looked for once an hour while the hours look dry', () async {
      watch(rain: true, savedAt: now);
      weather.hourly = (_) => hourlyJson(hour: {'pop': 0.1});
      await check(halfHour);
      expect(weather.paths, ['/data/2.5/forecast/hourly']);

      forecast(minutes: rainIn(0, lasting: 0));
      await check(halfHour);
      await check(halfHour);
      expect(oneCalls(), 1);
      expect(titles(), isEmpty);
      forecast(minutes: rainIn(0));
      await check(halfHour);
      expect(oneCalls(), 2);
      expect(titles(), ['Light rain • London']);
    });

    test('is looked for sooner when the hours say so', () async {
      watch(rain: true, savedAt: now);
      weather.hourly = (_) => hourlyJson(hour: {'pop': 0.2});
      forecast(minutes: rainIn(25));
      await check(halfHour);
      expect(titles(), ['Light rain starting in about 25 min • London']);
    });

    test('is not looked for again where there are no minutes', () async {
      watch(rain: true);
      forecast();
      await check();
      await check(halfHour);
      await check(hour);
      expect(oneCalls(), 1);
      await check(const Duration(hours: 24));
      expect(oneCalls(), 2);
    });
  });

  test('nothing is requested without a reason to', () async {
    await check();
    watch();
    await check();
    watch(alerts: true, rain: true, place: null);
    await check();
    watch(alerts: true, rain: true);
    notifications.allowed = false;
    await check();
    expect(weather.requests, isEmpty);
  });

  test('a failed check is made again next time', () async {
    watch(alerts: true);
    forecast(alerts: [alert('Wind')]);
    weather.offline = true;
    await check();
    weather.offline = false;
    await check(halfHour);
    expect(titles(), ['Wind • London']);
  });

  group('following the phone', () {
    setUp(() {
      location
        ..alwaysAllowed = true
        ..reading = (position: (lat: 9.06, lon: 7.49), problem: null);
      weather.reverse = (_) => [placeJson('Abuja', country: 'NG')];
      forecast(alerts: [alert('Dust')]);
    });

    test('checks where it is now, and looks up the name once', () async {
      // Loaded just before the first check, but for London.
      watch(
        alerts: true,
        follow: true,
        savedAt: now.add(halfHour),
        seen: const ['Dust|Met Office'],
      );
      await check(hour);
      await check(hour);
      expect(titles(), ['Dust • Abuja']);
      expect(notifications.shown.single.target.place.lat, 9.06);
      expect(weather.paths.where((p) => p.contains('reverse')), hasLength(1));
    });

    test('stays with the app if that found the phone later', () async {
      location.age = const Duration(hours: 2);
      watch(alerts: true, follow: true, savedAt: now);
      await check(hour);
      expect(titles(), ['Dust • London']);
    });

    test('does not happen unless it was turned on and allowed', () async {
      watch(alerts: true);
      await check(hour);
      files.memory = const WatchMemory();
      watch(alerts: true, follow: true, picked: true);
      await check(hour);
      files.memory = const WatchMemory();
      location.alwaysAllowed = false;
      watch(alerts: true, follow: true);
      await check(hour);
      expect(titles().toSet(), {'Dust • London'});
    });
  });
}
