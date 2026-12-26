import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/air_wheel.dart';
import 'package:climora/widgets/condition_cards.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  const poor = [55.01, 97.02, 44.22, 3.97, 1, 581.5];

  testWidgets('the card shows the level, its cause and advice', (tester) async {
    world.weather.air = (_) => airJson(level: 4, amounts: poor);
    await tester.pumpClimora(world);
    expect(find.text('Poor'), findsOneWidget);
    expect(find.text('Mostly fine dust (PM2.5)'), findsOneWidget);
    expect(find.textContaining('Take it easier outside'), findsOneWidget);
    double top(Type type) => tester.getTopLeft(find.byType(type)).dy;
    expect(top(AirCard), greaterThan(top(PressureCard)));
    expect(top(AirCard), lessThan(top(SunCard)));
  });

  testWidgets('the weather shows without it when it fails or is slow', (
    tester,
  ) async {
    world.weather.air = (_) => http.Response('{}', 500);
    await tester.pumpClimora(world);
    expect(find.byType(SunCard), findsOneWidget);
    expect(find.byType(AirCard), findsNothing);

    await tester.pumpWidget(const SizedBox());
    world.now = testNow.add(const Duration(minutes: 20));
    world.weather
      ..air = ((_) => airJson())
      ..airDelay = const Duration(seconds: 9);
    await tester.pumpClimora(world);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Now • England, GB'), findsOneWidget);
    expect(find.byType(AirCard), findsNothing);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('it moves on to the current hour, also offline', (tester) async {
    world.weather.air =
        (_) => {
          'list': [
            airHour(DateTime.utc(2026, 12, 24, 14), level: 2),
            airHour(DateTime.utc(2026, 12, 24, 15), level: 3),
            airHour(DateTime.utc(2026, 12, 24, 16), level: 5),
          ],
        };
    await tester.pumpClimora(world);
    expect(find.text('Fair'), findsOneWidget);
    world.now = DateTime.utc(2026, 12, 24, 15);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Moderate'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    world
      ..now = DateTime.utc(2026, 12, 24, 16, 30)
      ..weather.offline = true;
    await tester.pumpClimora(world);
    expect(find.text('Very poor'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping it shows the hours and what is in the air', (
    tester,
  ) async {
    world.weather.air = (_) => airJson(level: 4, amounts: poor);
    await tester.pumpClimora(world, size: const Size(411, 2400));
    await tester.tap(find.byType(AirCard));
    await tester.pumpAndSettle();
    expect(find.text('Now'), findsWidgets);
    expect(find.text('15:00'), findsOneWidget);
    // The worst first.
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Fine dust (PM2.5)'), lessThan(top('Dust (PM10)')));
    expect(top('Dust (PM10)'), lessThan(top('Ozone (O₃)')));
    expect(top('Ozone (O₃)'), lessThan(top('Next 24 hours')));
    expect(find.text('Poor • 55 µg/m³'), findsOneWidget);
    expect(find.text('Good • 582 µg/m³'), findsOneWidget);
  });

  testWidgets('tapping a slice brings its pollutants forward', (tester) async {
    world.weather.air =
        (_) =>
            airJson(level: 3, amounts: [19.5, 78.5, 57.6, 2.15, 0.7, 157.79]);
    await tester.pumpClimora(world, size: const Size(411, 2400));
    await tester.tap(find.byType(AirCard));
    await tester.pumpAndSettle();

    double sizeOf(String text) =>
        tester
            .widget<AnimatedScale>(
              find.ancestor(
                of: find.text(text),
                matching: find.byType(AnimatedScale),
              ),
            )
            .scale;
    const all = [
      'Dust (PM10)',
      'Fine dust (PM2.5)',
      'Ozone (O₃)',
      'Nitrogen dioxide (NO₂)',
      'Carbon monoxide (CO)',
      'Sulphur dioxide (SO₂)',
    ];
    List<String> forward() => all.where((t) => sizeOf(t) > 1).toList();
    // Nothing is selected at first.
    expect(all.map(sizeOf), everyElement(1));

    final middle = tester.getCenter(find.byType(AirWheel));
    Future<void> tap(Offset from) async {
      await tester.tapAt(middle + from);
      await tester.pumpAndSettle();
    }

    // The slices go clockwise, and the first one points up.
    await tap(const Offset(0, -90));
    expect(find.text('What is in the air • Good'), findsOneWidget);
    expect(forward(), all.sublist(2));
    // They look like one card.
    Iterable<BorderRadius> corners() => tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((box) => box.borderRadius)
        .whereType<BorderRadius>()
        .skip(2);
    expect(corners().map((c) => c.topLeft.x), [20, 0, 0, 0]);
    expect(corners().map((c) => c.bottomLeft.x), [0, 0, 0, 20]);
    await tap(const Offset(85, -28));
    expect(find.text('What is in the air • Fair'), findsOneWidget);
    expect(forward(), ['Fine dust (PM2.5)']);
    await tap(const Offset(-53, 73));
    expect(find.text('Nothing in the air is poor'), findsOneWidget);
    expect(forward(), isEmpty);

    // The same slice again, or the middle, lets go.
    for (final last in const [Offset(53, 73), Offset.zero]) {
      await tap(const Offset(53, 73));
      expect(forward(), ['Dust (PM10)']);
      await tap(last);
      expect(find.text('What is in the air'), findsOneWidget);
      expect(all.map(sizeOf), everyElement(1));
    }
  });
}
