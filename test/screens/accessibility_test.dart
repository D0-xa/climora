import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/alert_card.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  setUpAll(loadRealFonts);

  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  // Tall enough to have all of a page on screen.
  const tall = Size(411, 2400);

  testWidgets('each card, hour and day is read as one sentence', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    world.weather.oneCall =
        (_) => oneCallJson(
          hour: {
            'rain': {'1h': 0.1},
          },
        );
    await tester.pumpClimora(world, size: tall);

    for (final label in [
      'London, England, GB, Now, 12°, Broken clouds, feels like 12°, high 20°, low 5°',
      'Now, 10°, Broken clouds, 40% chance of precipitation',
      '16:00, 12°, Broken clouds, 40% chance of precipitation',
      'Wind, 18 kilometres per hour, Light, From northeast',
      'Humidity, 80%, Dew point 9°',
      'UV index, 1, Low',
      'Pressure, 1,013 millibars',
      'Sunrise 08:00, sunset 16:00',
      'Air quality, 2 out of 5, Fair, Mostly dust, Fine for almost everyone',
      '16:00, 40% chance of precipitation, less than 0.25 millimetres',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    // Their parts are not read again.
    expect(find.bySemanticsLabel('Dew point 9°'), findsNothing);

    final friday = find.bySemanticsLabel(
      'Friday 25 December, Broken clouds, high 21°, low 6°, '
      '40% chance of precipitation',
    );
    expect(
      tester.getSemantics(friday),
      isSemantics(isButton: true, hasTapAction: true),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Precipitation')),
      isSemantics(isSelected: true, hasTapAction: true),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Wind'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('16:00, 18 kilometres per hour, From northeast'),
      findsOneWidget,
    );

    // The air quality page.
    final air = tester.getSemantics(
      find.bySemanticsLabel(RegExp('^Air quality, ')),
    );
    expect(air, isSemantics(isButton: true, hasTapAction: true));
    await tester.tap(find.byType(AirCard));
    await tester.pumpAndSettle();
    for (final label in [
      '2 out of 5, Fair, Mostly dust, Fine for almost everyone',
      '16:00, 2, Fair',
      'Dust, Fair, 21 micrograms per cubic metre',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    // The slices are only drawn, so they have no widgets of their own.
    for (final label in [
      'Good, 5 pollutants, 93% of the way to fair',
      'Poor, nothing in the air',
    ]) {
      expect(find.semantics.byLabel(label), findsOne, reason: label);
    }
    final slice = find.semantics.byLabel(RegExp('^Fair, 1 pollutant'));
    expect(
      slice.evaluate().single,
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    tester.semantics.tap(slice);
    await tester.pumpAndSettle();
    expect(slice.evaluate().single, isSemantics(isSelected: true));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // The same sentence, now on its tab.
    await tester.tap(friday);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(friday),
      isSemantics(isSelected: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('alerts and rain are read as one sentence each', (tester) async {
    final semantics = tester.ensureSemantics();
    world.weather.oneCall =
        (_) => oneCallJson(
          minutes: List.filled(60, 1),
          alerts: [
            for (final event in ['Flood warning', 'Wind warning'])
              alertJson(
                event: event,
                start: testNow,
                end: testNow.add(const Duration(hours: 4)),
                text: 'Rivers are up to 2.5 m high. Stay away.',
              ),
          ],
        );
    await tester.pumpClimora(world);
    final card = find.bySemanticsLabel(
      'Weather alert, Flood warning, Rivers are up to 2.5 m high, '
      'Until 18:20, 1 more',
    );
    expect(
      tester.getSemantics(card),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(tester.getSize(card).height, greaterThanOrEqualTo(48));

    // The bars and their labels are not read as well.
    expect(
      find.bySemanticsLabel('Light rain for at least the next hour'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('60 min')), findsNothing);

    await tester.tap(find.byType(AlertCard));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Wind warning')),
      isSemantics(isHeader: true),
    );
    semantics.dispose();
  });

  testWidgets('loading is announced', (tester) async {
    final semantics = tester.ensureSemantics();
    world.weather.delay = const Duration(seconds: 1);
    await tester.pumpClimora(world, settle: false);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Loading the weather')),
      isSemantics(isLiveRegion: true),
    );
    await tester.pump(const Duration(seconds: 2));
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'every button has a label and is easy to hit, ${brightness.name}',
      (tester) async {
        final semantics = tester.ensureSemantics();
        if (brightness == Brightness.dark) {
          world.weather.oneCall = (_) => nightJson();
        }

        Future<void> check(String screen) async {
          await tester.loadImages();
          await expectLater(
            tester,
            meetsGuideline(labeledTapTargetGuideline),
            reason: screen,
          );
          // Not `androidTapTargetGuideline`, which leaves out the space around an
          // icon button that also takes taps.
          final buttons = find.byWidgetPredicate(
            (w) => w is ButtonStyleButton || w is IconButton || w is ListTile,
          );
          expect(buttons, findsWidgets);
          for (final button in buttons.evaluate()) {
            expect(
              button.size!.shortestSide,
              greaterThanOrEqualTo(48),
              reason: '$screen: ${button.widget}',
            );
          }
        }

        await tester.pumpClimora(world, size: tall);
        await check('main');

        await tester.tap(find.text('Friday 25 Dec'));
        await tester.pumpAndSettle();
        await check('day');
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.byType(SearchBar));
        await tester.pumpAndSettle();
        await check('search');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await check('settings');
        await tester.tap(find.text('Send feedback'));
        await tester.pumpAndSettle();
        await check('feedback');

        semantics.dispose();
      },
    );
  }
}
