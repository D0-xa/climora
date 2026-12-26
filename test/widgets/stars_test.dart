import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/stars.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  double time(WidgetTester tester) =>
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<StarPainter>()
          .single
          .time
          .value;

  testWidgets('stars twinkle on a clear night, while on screen', (
    tester,
  ) async {
    world.weather.oneCall =
        (_) => nightJson(current: {'weather': sky(800, '01n', 'clear sky')});
    await tester.pumpClimora(world, settle: false);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final before = time(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(time(tester), closeTo(before + 1, 0.01));

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('there are none by day', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(current: {'weather': sky(800, '01d', 'clear sky')});
    await tester.pumpClimora(world);
    expect(find.byType(Stars), findsNothing);
  });

  testWidgets('there are none behind clouds', (tester) async {
    world.weather.oneCall = (_) => nightJson();
    await tester.pumpClimora(world);
    expect(find.byType(Stars), findsNothing);
  });

  test('a shooting star is rare, and never there as the app opens', () {
    // The clock of the picture starts at 100.
    final seconds = [
      for (var t = 100.0; t < 100 + 10 * StarPainter.wait; t += 0.1)
        if (StarPainter.flightAt(t) != null) t - 100,
    ];
    expect(seconds.first, greaterThan(5));
    expect(seconds.length / 10, closeTo(9, 1));
  });
}
