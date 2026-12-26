import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/status_bar.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  final haze = find.byType(StatusBarHaze);
  double strength(WidgetTester tester) =>
      tester.widget<StatusBarHaze>(haze).strength;
  Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;

  Future<void> start(WidgetTester tester, Brightness brightness) async {
    tester.view.padding = const FakeViewPadding(top: 30);
    if (brightness == Brightness.dark) {
      world.weather.oneCall = (_) => nightJson();
    }
    await tester.pumpClimora(world);
  }

  testWidgets('content dissolves behind the status bar only when scrolled', (
    tester,
  ) async {
    await start(tester, Brightness.light);
    final blurs = find.descendant(
      of: haze,
      matching: find.byType(BackdropFilter),
    );
    expect(strength(tester), 0);
    // Nothing to draw, so the picture is untouched and costs nothing extra.
    expect(blurs, findsNothing);

    final page = find.byType(SingleChildScrollView).first;
    await tester.drag(page, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(strength(tester), 1);
    expect(blurs, findsWidgets);
    expect(tester.getRect(haze).top, 0);
    expect(tester.getRect(haze).width, 411);
    expect(tester.getRect(haze).bottom, inInclusiveRange(30, 50));
    expect(
      tester.widget<StatusBarHaze>(haze).color,
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
    );

    await tester.drag(page, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(strength(tester), 0);
  });

  testWidgets('scrolling the hours sideways does not show the haze', (
    tester,
  ) async {
    await start(tester, Brightness.light);
    final now = find.text('Now').first;
    final before = tester.getCenter(now).dx;
    await tester.drag(now, const Offset(-30, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(now).dx, lessThan(before));
    expect(strength(tester), 0);
  });

  for (final (theme, expected) in [
    (Brightness.light, Brightness.dark),
    (Brightness.dark, Brightness.light),
  ]) {
    testWidgets('icons stand out in the ${theme.name} theme', (tester) async {
      await start(tester, theme);
      expect(icons(), expected);

      await tester.ensureVisible(find.text('Friday 25 Dec'));
      await tester.tap(find.text('Friday 25 Dec'));
      await tester.pumpAndSettle();
      expect(icons(), expected);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(icons(), expected);
    });
  }

  testWidgets('icons stand out when nothing could be loaded', (tester) async {
    world.weather.offline = true;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await start(tester, Brightness.dark);
    expect(icons(), Brightness.light);
  });
}
