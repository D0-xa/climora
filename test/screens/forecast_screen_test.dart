import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/screens/forecast_screen.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/hour_forecast.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  Future<void> open(WidgetTester tester, String day) async {
    await tester.ensureVisible(find.text(day));
    await tester.tap(find.text(day));
    await tester.pumpAndSettle();
  }

  int selected(WidgetTester tester) =>
      tester.widget<TabBar>(find.byType(TabBar)).controller!.index;

  testWidgets('swiping changes the day, and stops at the ends', (tester) async {
    await tester.pumpClimora(world);
    await open(tester, 'Today');
    final page = find.descendant(
      of: find.byType(ForecastScreen),
      matching: find.byType(WindCard),
    );
    Future<void> swipe(double distance) async {
      await tester.ensureVisible(page);
      await tester.timedDrag(
        page,
        Offset(distance, 0),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
    }

    await swipe(200);
    expect(selected(tester), 0);
    await swipe(-200);
    expect(selected(tester), 1);
    expect(find.text('Friday 25 December'), findsOneWidget);
    // Too short to be meant.
    await swipe(-40);
    expect(selected(tester), 1);
    await tester.fling(page, const Offset(-60, 0), 1000);
    await tester.pumpAndSettle();
    expect(selected(tester), 2);
    await swipe(200);
    expect(selected(tester), 1);
  });

  testWidgets('the hours scroll without changing the day', (tester) async {
    await tester.pumpClimora(world);
    await open(tester, 'Friday 25 Dec');
    final hours = find.descendant(
      of: find.byType(ForecastScreen),
      matching: find.byType(HourForecast),
    );
    final hour = find.descendant(of: hours, matching: find.text('09:00'));
    final before = tester.getTopLeft(hour).dx;
    await tester.drag(hours, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(hour).dx, lessThan(before - 100));
    expect(selected(tester), 1);
  });

  testWidgets('keeps the date when the days move up after midnight', (
    tester,
  ) async {
    final container = await tester.pumpClimora(world);
    await open(tester, 'Saturday 26 Dec');
    expect(selected(tester), 2);

    Future<void> nextDay(int days) async {
      world.now = testNow.add(Duration(days: days));
      final start = world.now;
      world.weather.oneCall = (_) => oneCallJson(now: start);
      await container.read(forecastProvider.notifier).refresh();
      await tester.pumpAndSettle();
    }

    await nextDay(1);
    expect(selected(tester), 1);
    expect(find.text('Saturday 26 December'), findsOneWidget);

    // Once the day itself has passed, the closest one left is the first.
    await nextDay(3);
    expect(selected(tester), 0);
  });
}
