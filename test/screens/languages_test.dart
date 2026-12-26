import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/city.dart';
import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/day_forecast.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/long_texts.dart';
import '../support/pump_app.dart';

void main() {
  setUpAll(loadRealFonts);

  late FakeWorld world;
  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  void speak(WidgetTester tester, List<String> codes) =>
      tester.platformDispatcher.localesTestValue = [
        for (final code in codes) Locale(code),
      ];

  testWidgets('the app follows the languages of the phone', (tester) async {
    speak(tester, ['ar', 'fr', 'en']);
    await tester.pumpClimora(world);
    expect(find.text('Prévisions par heure'), findsOneWidget);
    expect(find.text('Max : 20° • Min : 5°'), findsOneWidget);

    speak(tester, ['de']);
    await tester.pumpAndSettle();
    expect(find.text('Stündliche Vorhersage'), findsOneWidget);

    // One that it doesn't have.
    speak(tester, ['zh']);
    await tester.pumpAndSettle();
    expect(find.text('Hourly forecast'), findsOneWidget);
  });

  testWidgets('a language can be chosen, and is kept', (tester) async {
    await tester.pumpClimora(world);
    world.weather.requests.clear();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Language'));
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();

    // At once, also Flutter's own texts.
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.byTooltip('Atrás'), findsOneWidget);
    expect(world.store.language, AppLanguage.spanish);
    await tester.goBack();
    expect(find.text('Pronóstico por horas'), findsOneWidget);
  });

  testWidgets('the summary of a day is only shown in English', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(day: {'summary': 'Expect a day of rain'});
    await world.store.saveLanguage(AppLanguage.french);
    await tester.pumpClimora(world);
    await tester.ensureVisible(find.byType(DayForecast));
    await tester.tap(find.textContaining('Vendredi 25'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Expect a day'), findsNothing);
    expect(find.textContaining('Nuageux'), findsWidgets);
  });

  testWidgets('cities saved by an older version get their name once', (
    tester,
  ) async {
    const london = City(name: 'London', lat: 51.5, lon: -0.12, country: 'GB');
    await world.store.saveCities([london]);
    world.weather
      ..reverse = ((_) => [placeJson('Lagos', country: 'NG')])
      ..direct =
          (_) => [
            placeJson('London', lat: 42.9, country: 'CA'),
            placeJson('London', names: {'fr': 'Londres', 'yo': 'Lọ́ndọ̀nù'}),
          ];
    int lookups() =>
        world.weather.paths.where((p) => p.contains('direct')).length;

    await tester.pumpClimora(world);
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    expect(find.text('London'), findsOneWidget);
    expect(lookups(), 0, reason: 'English needs no other name');
    await tester.goBack();

    speak(tester, ['fr']);
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(SearchBar));
      await tester.pumpAndSettle();
      expect(find.text('Londres'), findsOneWidget);
      await tester.goBack();
    }
    expect(world.store.cities.single.names, {'fr': 'Londres'});
    // Lagos, which is on screen, and London.
    expect(lookups(), 1);
  });

  testWidgets('the city on screen changes its name with the language', (
    tester,
  ) async {
    world.weather.reverse =
        (_) => [
          placeJson('London', names: {'fr': 'Londres'}),
        ];
    await tester.pumpClimora(world);
    expect(find.text('London'), findsOneWidget);
    await tester.choose('Language', 'Français');
    expect(find.text('Londres'), findsOneWidget);
    expect(find.text('London'), findsNothing);
  });

  for (final language in AppLanguage.values.skip(2)) {
    final texts = lookupAppText(Locale(language.code!));

    testWidgets('every screen fits in ${language.label}', (tester) async {
      fillWithLongTexts(world.weather);
      world.weather.air =
          (_) => airJson(level: 5, amounts: [999, 1999, 999, 999, 999, 99999]);
      await world.store.saveLanguage(language);

      Future<void> expectFits(String screen) async {
        for (final (size, scale) in const [
          (Size(320, 640), 1.0),
          (Size(320, 640), 2.0),
          (Size(411, 891), 1.0),
          (Size(411, 891), 1.3),
          (Size(891, 411), 1.3),
          (Size(1280, 800), 1.0),
        ]) {
          tester.resize(size, textScale: scale);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$screen at $size with $scale text',
          );
        }
        tester.resize(const Size(411, 891));
        await tester.pumpAndSettle();
      }

      Future<void> visit(Finder button, String screen) async {
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        await expectFits(screen);
        await tester.goBack();
      }

      await tester.pumpClimora(world);
      await tester.loadImages();
      await expectFits('main');
      await visit(find.byType(AirCard), 'air');
      await visit(find.byType(AlertCard), 'alerts');
      await visit(
        find.descendant(
          of: find.byType(DayForecast),
          matching: find.textContaining('25'),
        ),
        'day',
      );
      await tester.ensureVisible(find.byTooltip(texts.settings));
      await tester.tap(find.byTooltip(texts.settings));
      await tester.pumpAndSettle();
      await expectFits('settings');
      await visit(find.text(texts.sendFeedback), 'feedback');
      await visit(find.text(texts.privacy), 'privacy');
    });

    testWidgets('the first launch fits in ${language.label}', (tester) async {
      world.location.fail(LocationProblem.permissionNeeded);
      await world.store.saveLanguage(language);
      await tester.pumpClimora(world, size: const Size(320, 640));
      expect(find.text(texts.useMyLocation), findsOneWidget);
      tester.resize(const Size(320, 640), textScale: 2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
