import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/status_bar.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  final bar = find.descendant(
    of: find.byType(StatusBarBackdrop),
    matching: find.byWidgetPredicate(
      (w) => w is FadeTransition && w.child is ColoredBox,
    ),
  );
  double opacity(WidgetTester tester) =>
      tester.widget<FadeTransition>(bar).opacity.value;
  Brightness? icons() => SystemChrome.latestStyle?.statusBarIconBrightness;

  Future<void> start(WidgetTester tester, Brightness brightness) async {
    tester.view.padding = const FakeViewPadding(top: 30);
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    await tester.pumpClimora(world);
  }

  testWidgets('content is hidden behind the status bar only when scrolled', (
    tester,
  ) async {
    await start(tester, Brightness.light);
    expect(tester.getRect(bar), const Rect.fromLTWH(0, 0, 411, 30));
    expect(opacity(tester), 0);

    final page = find.byType(SingleChildScrollView).first;
    await tester.drag(page, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
    final color =
        (tester.widget<FadeTransition>(bar).child! as ColoredBox).color;
    expect(
      color,
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
    );

    await tester.drag(page, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(opacity(tester), 0);
  });

  testWidgets('scrolling the hours sideways does not show the bar', (
    tester,
  ) async {
    await start(tester, Brightness.light);
    final now = find.text('Now').first;
    final before = tester.getCenter(now).dx;
    await tester.drag(now, const Offset(-30, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(now).dx, lessThan(before));
    expect(opacity(tester), 0);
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
    await start(tester, Brightness.dark);
    expect(icons(), Brightness.light);
  });
}
