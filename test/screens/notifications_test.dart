import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/notifications.dart';
import 'package:climora/models/city.dart';
import 'package:climora/screens/alerts_screen.dart';
import 'package:climora/screens/settings_screen.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  final alert = alertJson(
    event: 'Wind',
    start: testNow,
    end: testNow.add(const Duration(days: 1)),
  );

  group('the settings', () {
    Finder row(String title) => find.widgetWithText(SwitchListTile, title);
    bool isOn(WidgetTester tester, String title) =>
        tester.widget<SwitchListTile>(row(title)).value;
    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openSettings(WidgetTester tester) async {
      await tester.pumpClimora(world);
      await tap(tester, find.byTooltip('Settings'));
    }

    const alerts = 'Weather alerts';
    const rain = 'Rain or snow soon';
    const follow = 'Follow my location';

    testWidgets('start with everything off', (tester) async {
      await openSettings(tester);
      expect(isOn(tester, alerts), isFalse);
      expect(isOn(tester, rain), isFalse);
      expect(row(follow), findsNothing);
      expect(world.checksAreOn, isNull);
      expect(world.watchFiles.watch, isNull);
    });

    testWidgets('tell the background check what to do', (tester) async {
      world.weather.oneCall =
          (_) => oneCallJson(
            alerts: [alert],
            minutes: [for (var i = 0; i < 60; i++) i < 25 ? 1 : 0],
          );
      await openSettings(tester);
      await tap(tester, row(alerts));
      expect(isOn(tester, alerts), isTrue);
      expect(world.checksAreOn, isTrue);
      final watch = world.watchFiles.watch!;
      expect(watch.choices, (alerts: true, rain: false, follow: false));
      expect(watch.place!.name, 'London');
      expect(watch.picked, isFalse);
      // It is on the main screen already.
      expect(watch.seen, ['Wind|Met Office']);
      expect(
        watch.wetUntil!.difference(watch.savedAt),
        const Duration(minutes: 25),
      );
      expect(world.store.notifications.alerts, isTrue);

      await tap(tester, row(alerts));
      expect(world.checksAreOn, isFalse);
    });

    testWidgets('let the check look at once without any weather', (
      tester,
    ) async {
      world.weather.offline = true;
      await openSettings(tester);
      await tap(tester, row(alerts));
      final watch = world.watchFiles.watch!;
      expect(
        watch.savedAt.isBefore(testNow.subtract(const Duration(days: 1))),
        isTrue,
      );
    });

    testWidgets('keep the time of a forecast that is too old to show', (
      tester,
    ) async {
      final old = testNow.subtract(const Duration(hours: 30));
      await world.store.saveForecast((
        city: const City(name: 'Paris', lat: 48.9, lon: 2.35),
        picked: false,
        oneCall: '{}',
        hourly: null,
        air: null,
        fetchedAt: old,
      ));
      world.weather.offline = true;
      await openSettings(tester);
      await tap(tester, row(alerts));
      final watch = world.watchFiles.watch!;
      expect(watch.place!.name, 'Paris');
      expect(watch.savedAt.isAtSameMomentAs(old), isTrue);
    });

    testWidgets('stay off without permission, and say where to give it', (
      tester,
    ) async {
      world.notifications.allows = false;
      await openSettings(tester);
      await tap(tester, row(rain));
      expect(find.text('Allow notifications in settings'), findsOneWidget);
      await tap(tester, find.text('Open settings'));
      expect(world.location.appSettingsOpened, 1);
      expect(isOn(tester, rain), isFalse);
      expect(world.checksAreOn, isNull);
    });

    testWidgets('turn on after allowing it in the phone\'s settings', (
      tester,
    ) async {
      Future<void> comeBack() async {
        tester.binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
      }

      world.notifications.allows = false;
      world.location.allowsAlways = false;
      await openSettings(tester);

      // Coming back without having allowed it changes nothing.
      await tap(tester, row(alerts));
      await tap(tester, find.text('Open settings'));
      await comeBack();
      expect(isOn(tester, alerts), isFalse);
      expect(world.store.notifications.alerts, isFalse);

      // Nor does it happen later, when nobody is asking for it.
      world.notifications.allowed = true;
      await comeBack();
      expect(isOn(tester, alerts), isFalse);

      world.notifications.allowed = false;
      await tap(tester, row(alerts));
      await tap(tester, find.text('Open settings'));
      world.notifications.allowed = true;
      await comeBack();
      expect(isOn(tester, alerts), isTrue);

      await tap(tester, row(follow));
      await tap(tester, find.text('Continue'));
      await tap(tester, find.text('Open settings'));
      world.location.alwaysAllowed = true;
      await comeBack();
      expect(isOn(tester, follow), isTrue);
      expect(world.watchFiles.watch!.choices.follow, isTrue);
    });

    testWidgets('notice when the phone turns them off', (tester) async {
      await openSettings(tester);
      await tap(tester, row(alerts));
      world.notifications.allowed = false;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(isOn(tester, alerts), isFalse);
    });

    testWidgets('explain following before asking for it', (tester) async {
      await openSettings(tester);
      await tap(tester, row(rain));
      await tap(tester, row(follow));
      expect(
        find.textContaining('while the app is closed or not in use'),
        findsOneWidget,
      );
      await tap(tester, find.text('Not now'));
      expect(isOn(tester, follow), isFalse);
      expect(world.location.alwaysAllowed, isFalse);

      await tap(tester, row(follow));
      await tap(tester, find.text('Continue'));
      expect(isOn(tester, follow), isTrue);
      expect(world.watchFiles.watch!.choices.follow, isTrue);
    });

    testWidgets('name the option for that as the phone does', (tester) async {
      world.location
        ..allowsAlways = false
        ..option = 'Toujours autoriser';
      await openSettings(tester);
      await tap(tester, row(rain));
      await tap(tester, row(follow));
      expect(find.textContaining('"Toujours autoriser"'), findsOneWidget);
      await tap(tester, find.text('Continue'));
      expect(find.textContaining('"Toujours autoriser"'), findsOneWidget);
      await tap(tester, find.text('Not now'));

      // Older versions of Android don't say what it is called.
      world.location.option = null;
      await tap(tester, row(follow));
      expect(find.textContaining('"Allow all the time"'), findsOneWidget);
    });

    testWidgets('help when following is refused', (tester) async {
      world.location.allowsAlways = false;
      await openSettings(tester);
      await tap(tester, row(rain));
      await tap(tester, row(follow));
      await tap(tester, find.text('Continue'));
      expect(find.text('Allow location all the time'), findsOneWidget);
      await tap(tester, find.text('Not now'));
      expect(isOn(tester, follow), isFalse);
      expect(isOn(tester, rain), isTrue);
    });

    testWidgets('explain why notifications can be late', (tester) async {
      await openSettings(tester);
      await tap(tester, find.byTooltip('Late or missing notifications'));
      expect(find.textContaining('battery saving'), findsOneWidget);
      expect(find.textContaining('emergency'), findsOneWidget);
      await tap(tester, find.text('Open settings'));
      expect(world.location.appSettingsOpened, 1);
    });

    testWidgets('are not there on an iPhone', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await openSettings(tester);
      final group = find.text('Notifications');
      debugDefaultTargetPlatformOverride = null;
      expect(group, findsNothing);
    });
  });

  testWidgets('the check follows the place the app opens with', (tester) async {
    await world.store.saveNotifications((
      alerts: true,
      rain: false,
      follow: false,
    ));
    await tester.pumpClimora(world);
    expect(world.watchFiles.watch!.place!.lat, 51.5);
    expect(world.checksAreOn, isTrue);

    world.now = testNow.add(const Duration(minutes: 30));
    world.location.reading = (position: (lat: 9.06, lon: 7.49), problem: null);
    world.weather.reverse = (_) => [placeJson('Abuja', country: 'NG')];
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(world.watchFiles.watch!.place!.name, 'Abuja');
    expect(world.watchFiles.watch!.savedAt.isAtSameMomentAs(world.now), isTrue);
  });

  group('tapping', () {
    NotificationTarget target({
      NotificationChannel channel = NotificationChannel.alerts,
      City place = const City(name: 'London', lat: 51.5, lon: -0.12),
      bool picked = false,
    }) => NotificationTarget(channel: channel, place: place, picked: picked);

    testWidgets('an alert opens its page, also from a closed app', (
      tester,
    ) async {
      world.weather.oneCall = (_) => oneCallJson(alerts: [alert]);
      world.notifications.launch = target();
      await tester.pumpClimora(world);
      expect(find.byType(AlertsScreen), findsOneWidget);
      expect(find.text('Wind'), findsOneWidget);

      // On top of the main screen, not of other pages.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      world.notifications.tap(target());
      await tester.pumpAndSettle();
      expect(find.byType(AlertsScreen), findsOneWidget);
      expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
    });

    testWidgets('an alert that is over just shows the weather', (tester) async {
      world.notifications.launch = target();
      await tester.pumpClimora(world);
      expect(find.byType(AlertsScreen), findsNothing);
      expect(find.widgetWithText(SearchBar, 'London'), findsOneWidget);
    });

    testWidgets('rain shows the weather there', (tester) async {
      await tester.pumpClimora(world);
      world.notifications.tap(
        target(
          channel: NotificationChannel.rain,
          place: const City(name: 'Kano', lat: 12, lon: 8.52, country: 'NG'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SearchBar, 'Kano'), findsOneWidget);
    });

    test('an unreadable notification is ignored', () {
      expect(NotificationTarget.fromPayload(null), isNull);
      expect(NotificationTarget.fromPayload('{"channel":"new"}'), isNull);
      final read = NotificationTarget.fromPayload(target().toPayload())!;
      expect((read.place.name, read.picked), ('London', false));
    });
  });
}
