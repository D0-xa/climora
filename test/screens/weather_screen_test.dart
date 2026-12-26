import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/models/city.dart';
import 'package:climora/state/cities.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/loading_weather.dart';
import 'package:climora/widgets/custom_shapes.dart';
import 'package:climora/widgets/sun_path.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

const _paris = City(name: 'Paris', lat: 48.85, lon: 2.35, country: 'FR');
const _lagos = City(name: 'Lagos', lat: 6.4, lon: 3.4, country: 'NG');

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
  }

  void leave(WidgetTester tester) => [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);

  void comeBack(WidgetTester tester) => [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);

  int oneCalls() =>
      world.weather.paths.where((p) => p.contains('onecall')).length;

  Future<void> pull(WidgetTester tester) async {
    await tester.fling(find.text('Hourly forecast'), const Offset(0, 500), 900);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('shows the weather for the device location', (tester) async {
    await tester.pumpClimora(world);
    expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    expect(find.text('Now • England, GB'), findsOneWidget);
    expect(find.text('High: 20° • Low: 5°'), findsOneWidget);
    expect(world.weather.requests, hasLength(4));
  });

  group('when nothing can be loaded', () {
    testWidgets('says why, and trying again works', (tester) async {
      world.weather.offline = true;
      await tester.pumpClimora(world);
      expect(find.text("Can't reach the Internet"), findsOneWidget);

      world.weather.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });

    testWidgets('a rejected key is not blamed on the connection', (
      tester,
    ) async {
      world.weather.oneCall = (_) => http.Response('{}', 401);
      await tester.pumpClimora(world);
      expect(find.textContaining("app's key"), findsOneWidget);
      expect(find.textContaining('Internet'), findsNothing);
    });

    testWidgets('loads by itself once the connection is back', (tester) async {
      world.weather.offline = true;
      await tester.pumpClimora(world);
      int attempts() =>
          world.weather.paths.where((p) => p.contains('onecall')).length;
      expect(attempts(), 1);

      for (final (i, seconds) in [5, 10, 20, 30, 30].indexed) {
        await tester.pump(Duration(seconds: seconds - 1));
        expect(attempts(), i + 1, reason: 'before $seconds s');
        await tester.pump(const Duration(seconds: 1));
        expect(attempts(), i + 2, reason: 'after $seconds s');
        // No spinner in between.
        expect(find.text("Can't reach the Internet"), findsOneWidget);
      }

      world.weather.offline = false;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);

      final loaded = attempts();
      await tester.pump(const Duration(minutes: 5));
      expect(attempts(), loaded);
    });

    testWidgets('shows a spinner once the connection is back', (tester) async {
      final message = find.text("Can't reach the Internet");
      final spinner = find.byType(CircularProgressIndicator);
      world.weather.offline = true;
      await tester.pumpClimora(world);
      expect(spinner, findsNothing);

      world.weather
        ..offline = false
        ..delay = const Duration(seconds: 2);
      // The message fading in took some of the 5 seconds.
      await tester.pump(const Duration(milliseconds: 4600));
      expect(message, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(message, findsNothing);
      expect(spinner, findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
      expect(spinner, findsNothing);
    });

    testWidgets('goes back to the message if a slow retry fails', (
      tester,
    ) async {
      final message = find.text("Can't reach the Internet");
      world.weather.offline = true;
      await tester.pumpClimora(world);

      var tries = 0;
      world.weather
        ..offline = false
        ..delay = const Duration(seconds: 2)
        ..oneCall = (uri) {
          if (tries++ == 0) throw http.ClientException('Connection lost', uri);
          return oneCallJson();
        };
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(message, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(message, findsOneWidget);

      // And keeps trying.
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });

    testWidgets('does not look for the device on every attempt', (
      tester,
    ) async {
      await world.store.saveLastPosition((lat: 10, lon: 20));
      world.location.fail(LocationProblem.permissionNeeded);
      world.weather.offline = true;
      await tester.pumpClimora(world);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(world.location.reads, 1);
      expect(world.weather.requests.last.queryParameters['lat'], '10.0');
    });

    testWidgets('waits while the app is in the background', (tester) async {
      world.weather.offline = true;
      await tester.pumpClimora(world);
      final requests = world.weather.requests.length;

      leave(tester);
      await tester.pump(const Duration(minutes: 5));
      expect(world.weather.requests, hasLength(requests));

      world.weather.offline = false;
      comeBack(tester);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });

    testWidgets('only a lost connection is retried', (tester) async {
      for (final status in [401, 429, 500]) {
        world.weather.oneCall = (_) => http.Response('{}', status);
        await tester.pumpClimora(world);
        final requests = world.weather.requests.length;
        await tester.pump(const Duration(minutes: 5));
        expect(world.weather.requests, hasLength(requests), reason: '$status');
        await tester.pumpWidget(const SizedBox());
      }
    });

  });

  group('without a location', () {
    final useLocation = find.text('Use my location');

    setUp(() {
      world.location.fail(LocationProblem.permissionNeeded);
      world.weather.direct = (_) => [
        placeJson('Paris', lat: 48.85, lon: 2.35, country: 'FR'),
      ];
    });

    Future<void> pickParis(WidgetTester tester) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField).last, 'Paris');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('FR'));
      await tester.pumpAndSettle();
    }

    testWidgets('the first launch explains before the system asks', (
      tester,
    ) async {
      await tester.pumpClimora(world);
      expect(find.text('See the weather where you are'), findsOneWidget);
      expect(world.location.asks, 0);
      expect(world.weather.requests, isEmpty);

      world.location.reading = (
        position: (lat: 51.5, lon: -0.12),
        problem: null,
      );
      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      expect(world.location.asks, 1);
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });

    testWidgets('someone who refuses can search instead', (tester) async {
      await tester.pumpClimora(world);
      world.location.fail(LocationProblem.permissionDenied);
      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      expect(find.text("Climora can't use your location"), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await pickParis(tester);
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(SearchBar, 'Paris'), findsOneWidget);
      expect(find.text('Now • FR'), findsOneWidget);
    });

    testWidgets('trying again keeps a city that failed to load', (
      tester,
    ) async {
      await tester.pumpClimora(world);
      world.weather.oneCall = (_) => http.Response('{}', 500);
      await pickParis(tester);
      expect(find.text('Try again'), findsOneWidget);

      world.weather.oneCall = (_) => oneCallJson();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'Paris'), findsOneWidget);
    });

    testWidgets('settings are offered once the system stops asking', (
      tester,
    ) async {
      await tester.pumpClimora(world);
      world.location.fail(LocationProblem.permissionBlocked);
      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(world.location.appSettingsOpened, 0);

      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(world.location.appSettingsOpened, 1);
    });

    testWidgets('asking from the search list puts the keyboard away', (
      tester,
    ) async {
      await tester.pumpClimora(world);
      world.location.fail(LocationProblem.permissionBlocked);
      await openSearch(tester);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.text('Use current location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      // Opening it again while leaving the app can get its height stuck.
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('a location that is off can be turned on', (tester) async {
      world.location.fail(LocationProblem.serviceOff);
      await tester.pumpClimora(world);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(world.location.locationSettingsOpened, 1);
    });
  });

  testWidgets('a failed refresh keeps the weather and says so', (tester) async {
    await tester.pumpClimora(world);
    world
      ..now = testNow.add(const Duration(minutes: 30))
      ..weather.offline = true;
    await pull(tester);
    expect(find.text("Can't reach the Internet"), findsOneWidget);
    expect(find.text('High: 20° • Low: 5°'), findsOneWidget);
  });

  testWidgets('says so when a pull finds nothing newer', (tester) async {
    final message = find.text('Already up to date');
    await tester.pumpClimora(world);
    world.now = testNow.add(const Duration(minutes: 5));
    await pull(tester);
    expect(message, findsOneWidget);
    expect(oneCalls(), 1);

    await tester.pumpAndSettle(const Duration(seconds: 5));
    world.now = testNow.add(const Duration(minutes: 15));
    await pull(tester);
    expect(message, findsNothing);
    expect(find.text('Weather info updated'), findsOneWidget);
    expect(oneCalls(), 2);
  });

  testWidgets('another city is not called an update', (tester) async {
    final app = await tester.pumpClimora(world);
    world.now = testNow.add(const Duration(minutes: 30));
    const tokyo = City(name: 'Tokyo', lat: 35.7, lon: 139.7, country: 'JP');
    app.read(savedCitiesProvider.notifier).add(tokyo);
    await app.read(forecastProvider.notifier).show(tokyo);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SearchBar, 'Tokyo'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('says how old the weather is, by the minute', (tester) async {
    await tester.pumpClimora(world);
    world.now = testNow.add(const Duration(minutes: 12));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Updated 12 min ago • England, GB'), findsOneWidget);
    world.now = testNow.add(const Duration(minutes: 13));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Updated 13 min ago • England, GB'), findsOneWidget);
  });

  testWidgets('coming back refreshes old weather only', (tester) async {
    await tester.pumpClimora(world);
    for (final (minutes, calls) in [(5, 1), (30, 2)]) {
      leave(tester);
      world.now = testNow.add(Duration(minutes: minutes));
      comeBack(tester);
      await tester.pumpAndSettle();
      expect(oneCalls(), calls, reason: 'after $minutes min');
      // Only when there is something new.
      expect(
        find.text('Weather info updated'),
        calls == 1 ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('coming back after allowing the location loads the weather', (
    tester,
  ) async {
    world.location.fail(LocationProblem.permissionNeeded);
    await tester.pumpClimora(world);
    leave(tester);
    world.location.reading = (
      position: (lat: 51.5, lon: -0.12),
      problem: null,
    );
    comeBack(tester);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    expect(world.location.asks, 0);
  });

  testWidgets('an offline launch shows the saved weather and keeps trying', (
    tester,
  ) async {
    final old = find.text('Updated 3 h ago • England, GB');
    await tester.pumpClimora(world);
    await tester.pumpWidget(const SizedBox());
    world
      ..now = testNow.add(const Duration(hours: 3))
      ..weather.offline = true;
    await tester.pumpClimora(world);
    expect(old, findsOneWidget);
    expect(find.text("Can't reach the Internet"), findsOneWidget);

    // Said once, not on every attempt.
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text("Can't reach the Internet"), findsNothing);
    expect(oneCalls(), greaterThan(3));

    world.weather.offline = false;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(old, findsNothing);
    expect(find.text('Now • England, GB'), findsOneWidget);
  });

  group('when finding the device is slow', () {
    final london = find.widgetWithText(SearchBar, 'London');

    setUp(() async {
      await world.store.saveLastPosition((lat: 51.5, lon: -0.12));
      world.location.delay = const Duration(seconds: 8);
      world.weather.reverse =
          (uri) => [
            uri.queryParameters['lat'] == '51.5'
                ? placeJson('London')
                : placeJson('Leeds', lat: 53.8, lon: -1.55),
          ];
    });

    testWidgets('starts with where it was, and stays there', (tester) async {
      await tester.pumpClimora(world);
      expect(london, findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(london, findsOneWidget);
      expect(oneCalls(), 1);
    });

    testWidgets('moves on if it is somewhere else', (tester) async {
      world.location.reading = (
        position: (lat: 53.8, lon: -1.55),
        problem: null,
      );
      await tester.pumpClimora(world);
      expect(london, findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'Leeds'), findsOneWidget);
      expect(oneCalls(), 2);
    });
  });

  testWidgets('changing units updates everything without a request', (
    tester,
  ) async {
    world.weather.oneCall =
        (_) => oneCallJson(
          hour: {
            'rain': {'1h': 2.54},
          },
        );
    await tester.pumpClimora(world);
    expect(find.text('2.5'), findsWidgets);
    world.weather.requests.clear();

    await tester.choose('Temperature', 'Fahrenheit (°F)');
    await tester.choose('Precipitation', 'Inches (in)');
    expect(find.text('High: 68° • Low: 41°'), findsOneWidget);
    expect(find.text('0.10'), findsWidgets);
    expect(find.text('2.5'), findsNothing);
    expect(world.weather.requests, isEmpty);
  });

  testWidgets('gauges move to the new value when the weather changes', (
    tester,
  ) async {
    // Tall enough to keep the card in view the whole time.
    final container = await tester.pumpClimora(
      world,
      size: const Size(411, 2400),
    );
    double level() =>
        tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(PressureCard),
                matching: find.byType(CustomPaint),
              ),
            )
            .map((paint) => paint.painter)
            .whereType<DialPainter>()
            .single
            .level;
    expect(level(), closeTo(0.63, 0.001));

    world
      ..now = testNow.add(const Duration(minutes: 30))
      ..weather.oneCall = (_) => oneCallJson(current: {'pressure': 970});
    await container.read(forecastProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(level(), closeTo(0.2, 0.001));

    // Records are about 870 and 1085.
    for (final (minutes, pressure, end) in [(60, 870, 0), (90, 1085, 1)]) {
      world
        ..now = testNow.add(Duration(minutes: minutes))
        ..weather.oneCall = (_) => oneCallJson(current: {'pressure': pressure});
      await container.read(forecastProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(level(), end);
      expect(tester.takeException(), isNull);
    }
    expect(find.text('1,085', findRichText: true), findsOneWidget);
  });

  testWidgets('the keyboard does not shrink the page', (tester) async {
    await tester.pumpClimora(world);
    double height() => tester.getSize(find.byType(RefreshIndicator)).height;
    expect(height(), 891);
    tester.view.viewInsets = const FakeViewPadding(bottom: 343);
    await tester.pumpAndSettle();
    expect(height(), 891);
  });

  group('search', () {
    testWidgets('says so when the device cannot be found, until it is', (
      tester,
    ) async {
      final button = find.text('Use current location');
      final message = find.text("Can't find your location right now");
      await world.store.saveLastPosition((lat: 51.5, lon: -0.12));
      world.location.fail(LocationProblem.unavailable);
      await tester.pumpClimora(world);
      await openSearch(tester);
      expect(message, findsNothing);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(message, findsOneWidget);
      expect(button, findsOneWidget);

      world.location.reading = (
        position: (lat: 51.5, lon: -0.12),
        problem: null,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(message, findsNothing);
      expect(button, findsNothing);
      expect(find.text('Current location'), findsOneWidget);
    });

    testWidgets('the device may have moved after 10 minutes', (tester) async {
      final button = find.text('Use current location');
      world.location.age = const Duration(minutes: 4);
      await tester.pumpClimora(world);
      await openSearch(tester);
      expect(find.text('Current location'), findsOneWidget);
      expect(find.text('From your device'), findsOneWidget);

      // Also while the list stays open.
      world.now = testNow.add(const Duration(minutes: 6));
      await tester.pump(const Duration(minutes: 6));
      await tester.pumpAndSettle();
      expect(find.text('Current location'), findsNothing);
      expect(find.text('Based on your past activity'), findsOneWidget);

      // The phone may only have an old position to offer.
      world.location.age = const Duration(minutes: 40);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
      expect(find.text("Can't find your location right now"), findsOneWidget);

      world.location.age = Duration.zero;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      expect(find.text('Current location'), findsOneWidget);
    });

    testWidgets('saved cities load only once the list is open', (tester) async {
      await world.store.saveCities([_paris, _lagos]);
      await tester.pumpClimora(world);
      expect(world.weather.paths, isNot(contains('/data/2.5/weather')));

      await openSearch(tester);
      expect(find.text('Paris'), findsOneWidget);
      expect(find.text('18° • Light rain'), findsNWidgets(2));
      // The main screen's weather is the device's too.
      expect(find.text('12° • Broken clouds'), findsOneWidget);
      expect(
        world.weather.paths.where((path) => path == '/data/2.5/weather'),
        hasLength(2),
      );
    });

    testWidgets('one city failing leaves the rest usable', (tester) async {
      await world.store.saveCities([_paris, _lagos]);
      world.weather.current =
          (uri) =>
              uri.queryParameters['lat'] == '6.4'
                  ? http.Response('{}', 500)
                  : currentJson();
      await tester.pumpClimora(world);
      await openSearch(tester);
      expect(find.text('Weather unavailable'), findsOneWidget);
      expect(find.text('18° • Light rain'), findsOneWidget);
    });

    testWidgets('undo brings a removed city back into the open list', (
      tester,
    ) async {
      await world.store.saveCities([_paris, _lagos]);
      await tester.pumpClimora(world);
      await openSearch(tester);
      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove Paris'));
      await tester.pumpAndSettle();
      expect(find.text('Paris'), findsNothing);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Paris'), findsOneWidget);
      expect(world.store.cities, [_paris, _lagos]);
    });

    testWidgets('picking a result shows it and offers to save it', (
      tester,
    ) async {
      world.weather.direct =
          (_) => [
            placeJson('Lagos', lat: 6.4, lon: 3.4, country: 'NG'),
            placeJson('Lagos', lat: 37.1, lon: -8.6, country: 'PT'),
          ];
      await tester.pumpClimora(world);
      await openSearch(tester);
      await tester.enterText(find.byType(TextField).last, 'Lagos');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PT'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(SearchBar, 'Lagos'), findsOneWidget);
      expect(find.text('Now • PT'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(world.store.cities.single.country, 'PT');
    });

    testWidgets('a picked city shows shapes until it has loaded', (
      tester,
    ) async {
      final loading = find.byType(LoadingWeather);
      await world.store.saveCities([_paris]);
      await tester.pumpClimora(world);
      Future<void> pick() async {
        await openSearch(tester);
        world.weather.delay = const Duration(seconds: 2);
        await tester.tap(find.text('Paris'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await pick();
      expect(loading, findsOneWidget);
      expect(find.widgetWithText(SearchBar, 'Paris'), findsOneWidget);
      expect(find.text('Now • England, GB'), findsNothing);

      // Back to the last place if it can't be loaded.
      world.weather
        ..oneCall = ((_) => http.Response('', 500))
        ..delay = Duration.zero;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(loading, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('closing it without picking keeps the city name', (
      tester,
    ) async {
      await tester.pumpClimora(world);
      await openSearch(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });
  });

  testWidgets('the arrow stays level with the fill beside it', (tester) async {
    await tester.pumpClimora(world, size: const Size(411, 2400));
    final card = find.byType(HumidityCard);
    final arrow = find.descendant(
      of: card,
      matching: find.byIcon(Icons.arrow_right_rounded),
    );
    final fill = find.descendant(
      of: find.descendant(
        of: card,
        matching: find.byType(FractionallySizedBox),
      ),
      matching: find.byType(ColoredBox),
    );
    void expectLevel() => expect(
      tester.getCenter(arrow).dy,
      closeTo(tester.getTopLeft(fill).dy, 0.5),
    );

    final before = tester.getCenter(arrow).dy;
    expectLevel();
    world
      ..now = testNow.add(const Duration(minutes: 30))
      ..weather.oneCall = (_) => oneCallJson(current: {'humidity': 20});
    await ProviderScope.containerOf(
      tester.element(card),
    ).read(forecastProvider.notifier).refresh();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expectLevel();
    expect(tester.getCenter(arrow).dy, greaterThan(before));
    await tester.pumpAndSettle();
    expectLevel();
  });

  testWidgets('picking another day moves the gauges from the last one', (
    tester,
  ) async {
    await tester.pumpClimora(world, size: const Size(411, 2400));
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    SunPathPainter sun() =>
        tester
            .widgetList<CustomPaint>(
              find.descendant(
                of: find.byType(SunCard),
                matching: find.byType(CustomPaint),
              ),
            )
            .map((paint) => paint.painter)
            .whereType<SunPathPainter>()
            .single;
    expect(sun().now, 0);
    expect(sun().tint, greaterThan(0));

    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(sun().now, 0);
    await tester.pump(const Duration(milliseconds: 500));
    final halfway = sun().now;
    expect(halfway, greaterThan(0));
    await tester.pumpAndSettle();
    final today = sun().now;
    expect(sun().tint, 0);
    expect(today, greaterThan(halfway));

    await tester.tap(find.text('Sat'));
    await tester.pump();
    expect(sun().now, today);
    await tester.pumpAndSettle();
    expect(sun().now, 0);
  });

  testWidgets('sun times sit under the crossings when there is room', (
    tester,
  ) async {
    await tester.pumpClimora(world, size: const Size(411, 2400));
    final card = find.byType(SunCard);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));
    double left(String text) =>
        tester.getTopLeft(inCard(text)).dx - tester.getTopLeft(card).dx;
    double centre(String text) => tester.getCenter(inCard(text)).dx;
    // Symmetrical, because this sun is up from 8 to 16.
    expect(centre('08:00'), closeTo(centre('Sunrise'), 0.1));
    expect(
      centre('08:00') + centre('16:00'),
      closeTo(2 * tester.getCenter(card).dx, 0.1),
    );
    expect(left('08:00'), greaterThan(40));

    // The card is half as wide on the day screen.
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    expect(left('08:00'), 14);
  });

  testWidgets('only today shows where the sun is', (tester) async {
    await tester.pumpClimora(world);
    await tester.ensureVisible(find.text('Friday 25 Dec'));
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    expect(tester.widget<SunCard>(find.byType(SunCard)).now, isNull);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(tester.widget<SunCard>(find.byType(SunCard)).now, isNotNull);
  });

  testWidgets('a day without hourly data still opens', (tester) async {
    await tester.pumpClimora(world);
    await tester.ensureVisible(find.text('Tuesday 29 Dec'));
    await tester.tap(find.text('Tuesday 29 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday 29 December'), findsOneWidget);
    expect(find.text('Hourly forecast'), findsNothing);
  });

  testWidgets('polar places say the sun does not rise', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(current: {'sunrise': 0, 'sunset': 0});
    await tester.pumpClimora(world);
    expect(find.textContaining("doesn't rise or set"), findsOneWidget);
  });
}
