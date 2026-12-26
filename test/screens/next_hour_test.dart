import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/hour_forecast.dart';
import 'package:climora/widgets/next_hour_card.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  final rainLater = [...List.filled(32, 0), ...List.filled(28, 1.5)];

  testWidgets('there is no card when it stays dry, or is not known', (
    tester,
  ) async {
    world.weather.oneCall = (_) => oneCallJson(minutes: List.filled(60, 0));
    await tester.pumpClimora(world);
    expect(find.byType(NextHourCard), findsNothing);

    await tester.pumpWidget(const SizedBox());
    world.now = testNow.add(const Duration(minutes: 20));
    world.weather.oneCall = (_) => oneCallJson();
    await tester.pumpClimora(world);
    expect(find.byType(NextHourCard), findsNothing);
  });

  testWidgets('it sits between the alerts and the hours', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(
          minutes: rainLater,
          alerts: [
            alertJson(
              event: 'Rain',
              start: testNow,
              end: testNow.add(const Duration(hours: 1)),
            ),
          ],
        );
    await tester.pumpClimora(world);
    expect(find.text('Light rain starting in 32 min'), findsOneWidget);
    expect(find.text('60 min'), findsOneWidget);
    double top(Type type) => tester.getTopLeft(find.byType(type)).dy;
    expect(top(NextHourCard), greaterThan(top(AlertCard)));
    expect(top(NextHourCard), lessThan(top(HourForecast)));
    // It comes with the weather, not in a request of its own.
    expect(world.weather.requests, hasLength(4));
  });

  testWidgets('it counts down, and goes away with the last minutes', (
    tester,
  ) async {
    world.weather.oneCall = (_) => oneCallJson(minutes: rainLater);
    await tester.pumpClimora(world);
    for (final (minutes, text) in [
      (12, 'Light rain starting in 20 min'),
      (32, 'Light rain for at least the next 28 min'),
      (50, 'Light rain for at least the next 10 min'),
    ]) {
      world.now = testNow.add(Duration(minutes: minutes));
      await tester.pump(const Duration(minutes: 1));
      expect(find.text(text), findsOneWidget);
    }
    world.now = testNow.add(const Duration(minutes: 51));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.byType(NextHourCard), findsNothing);
  });

  testWidgets('an offline launch leaves out the minutes that have passed', (
    tester,
  ) async {
    world.weather.oneCall = (_) => oneCallJson(minutes: rainLater);
    await tester.pumpClimora(world);
    await tester.pumpWidget(const SizedBox());
    world
      ..now = testNow.add(const Duration(minutes: 22))
      ..weather.offline = true;
    await tester.pumpClimora(world);
    expect(find.text('Light rain starting in 10 min'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
