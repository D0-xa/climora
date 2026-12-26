import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/open_weather_api.dart' show Json;
import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/hour_forecast.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  // It is Thursday 14:20 there.
  DateTime utc(int day, int hour) => DateTime.utc(2026, 12, day, hour);
  final flood = alertJson(
    event: 'Flood warning',
    start: utc(24, 9),
    end: utc(24, 18),
    text: 'Rivers are high.',
    tags: ['Flood'],
  );
  final wind = alertJson(
    event: 'Wind warning',
    start: utc(26, 6),
    end: utc(26, 21),
    text: 'Gusts of 90 km/h.',
    tags: ['Wind'],
  );

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  void send(List<Json> alerts) =>
      world.weather.oneCall = (_) => oneCallJson(alerts: alerts);

  testWidgets('there is no card without alerts', (tester) async {
    await tester.pumpClimora(world);
    expect(find.byType(AlertCard), findsNothing);
  });

  testWidgets('the card shows the first alert, above the hours', (
    tester,
  ) async {
    send([wind, flood]);
    await tester.pumpClimora(world);
    expect(find.text('Flood warning'), findsOneWidget);
    expect(find.text('Rivers are high.'), findsOneWidget);
    expect(find.text('Until 18:00 · +1 more'), findsOneWidget);
    expect(find.byIcon(Icons.flood), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(AlertCard)).dy,
      lessThan(tester.getTopLeft(find.byType(HourForecast)).dy),
    );
    // Alerts come with the weather, not in a request of their own.
    expect(world.weather.requests, hasLength(4));
  });

  testWidgets('alerts go away when they end, while the app is open', (
    tester,
  ) async {
    send([flood, wind]);
    await tester.pumpClimora(world);
    world.now = utc(24, 18);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Flood warning'), findsNothing);
    expect(find.text('Wind warning'), findsOneWidget);
    expect(find.text('From Sat 06:00'), findsOneWidget);

    world.now = utc(26, 6);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Until 21:00'), findsOneWidget);
    world.now = utc(26, 21);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.byType(AlertCard), findsNothing);
  });

  testWidgets('an offline launch leaves out alerts that are over', (
    tester,
  ) async {
    send([flood, wind]);
    await tester.pumpClimora(world);
    await tester.pumpWidget(const SizedBox());
    world
      ..now = utc(24, 19)
      ..weather.offline = true;
    await tester.pumpClimora(world);
    expect(find.text('Flood warning'), findsNothing);
    expect(find.text('Wind warning'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping the card shows every alert in full', (tester) async {
    send([flood, wind]);
    await tester.pumpClimora(world);
    await tester.tap(find.byType(AlertCard));
    await tester.pumpAndSettle();
    for (final text in [
      'Flood warning',
      'In force until 18:00',
      'Rivers are high.',
      'Wind warning',
      'From Sat 06:00 until Sat 21:00',
      'Gusts of 90 km/h.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Issued by Met Office'), findsNWidgets(2));

    // Also while the page is open.
    world.now = utc(24, 18);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Flood warning'), findsNothing);
    world.now = utc(26, 21);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('These alerts are over.'), findsOneWidget);
  });

  testWidgets('links in the text open, or say that they cannot', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    send([
      {...flood, 'description': 'See www.weather.gov/seattle, or ask a@b.org.'},
    ]);
    await tester.pumpClimora(world);
    await tester.tap(find.byType(AlertCard));
    await tester.pumpAndSettle();
    expect(world.links, isEmpty);

    final site = find.textRange.ofSubstring('www.weather.gov/seattle');
    await tester.tapOnText(site);
    await tester.tapOnText(find.textRange.ofSubstring('a@b.org'));
    await tester.pumpAndSettle();
    expect(world.links.map((link) => '$link'), [
      'https://www.weather.gov/seattle',
      'mailto:a@b.org',
    ]);
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.semantics.byPredicate(
        (node) =>
            node.label == 'www.weather.gov/seattle' &&
            node.flagsCollection.isLink,
      ),
      findsOne,
    );

    world.canOpenLinks = false;
    await tester.tapOnText(site);
    await tester.pump();
    expect(find.text("Can't open this link"), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('times follow the place and the chosen clock', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(
          timezone: 'Asia/Tokyo',
          offset: 9 * 3600,
          alerts: [flood],
        );
    await tester.pumpClimora(world, twentyFourHour: false);
    // 18:00 UTC is 3 AM there, but it is already 11:20 PM on Thursday.
    expect(find.text('Until Fri 3:00 AM'), findsOneWidget);
  });
}
