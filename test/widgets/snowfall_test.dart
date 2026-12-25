import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/snowfall.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async {
    world = await FakeWorld.create();
    world.weather.oneCall =
        (_) => oneCallJson(current: {'weather': sky(601, '13d', 'snow')});
  });
  tearDown(() => world.close());

  double time(WidgetTester tester) =>
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<SnowPainter>()
          .single
          .time
          .value;

  testWidgets('snow falls while it is on screen', (tester) async {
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
    // Settles, because nothing moves any more.
    await tester.pumpAndSettle();
    final hidden = time(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(time(tester), hidden);
  });

  testWidgets('snow stays still when animations are off', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pumpClimora(world);
    expect(find.byType(Snowfall), findsOneWidget);
    expect(time(tester), 100);
  });

  testWidgets('rain has none', (tester) async {
    world.weather.oneCall =
        (_) => oneCallJson(current: {'weather': sky(500, '10d', 'rain')});
    await tester.pumpClimora(world);
    expect(find.byType(Snowfall), findsNothing);
  });
}
