import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/day_forecast.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

/// How new weather replaces what is on screen.
void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  Finder startingWith(String text) => find.textContaining(RegExp('^$text'));

  /// Opens the app with weather from an hour ago, while a new alert is loading.
  Future<void> openWithOldWeather(WidgetTester tester) async {
    await tester.pumpClimora(world);
    await tester.pumpWidget(const SizedBox());
    world.now = testNow.add(const Duration(hours: 1));
    world.weather
      ..delay = const Duration(seconds: 1)
      ..oneCall =
          (_) => oneCallJson(
            alerts: [
              alertJson(
                event: 'Wind',
                start: testNow,
                end: testNow.add(const Duration(days: 1)),
              ),
            ],
          );
    await tester.pumpClimora(world, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('says that it is updating, and fades the news in', (
    tester,
  ) async {
    await openWithOldWeather(tester);
    expect(startingWith('Updating'), findsOneWidget);
    expect(find.byType(AlertCard), findsNothing);
    double days() => tester.getTopLeft(find.byType(DayForecast)).dy;
    final before = days();

    // The rest moves down for the alert little by little.
    final moves = <double>[];
    var last = before;
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      moves.add(days() - last);
      last = days();
    }
    await tester.pumpAndSettle();
    expect(find.byType(AlertCard), findsOneWidget);
    expect(startingWith('Now •'), findsOneWidget);
    expect(days(), greaterThan(before + 50));
    expect(moves.reduce((a, b) => a > b ? a : b), lessThan(10));
  });

  testWidgets('cards do not wait for their pictures to get their height', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    double days() => tester.getTopLeft(find.byType(DayForecast)).dy;
    final before = days();
    await tester.loadImages();
    expect(days(), before);
  });

  testWidgets('stays at the place the user has scrolled to', (tester) async {
    await openWithOldWeather(tester);
    await tester.dragFrom(const Offset(200, 500), const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 100));
    final before = tester.getTopLeft(find.byType(DayForecast)).dy;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(AlertCard), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(DayForecast)).dy,
      moreOrLessEquals(before, epsilon: 1),
    );
  });

  testWidgets('goes back to the age if the update fails', (tester) async {
    await openWithOldWeather(tester);
    world.weather.oneCall = (_) => http.Response('{}', 500);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(startingWith('Updating'), findsNothing);
    expect(startingWith('Updated 1 h ago'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
