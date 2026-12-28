import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/system_bars.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  Finder at({required bool bottom}) => find.byWidgetPredicate(
    (widget) => widget is SystemBarHaze && widget.atBottom == bottom,
  );
  final haze = at(bottom: false);
  final bottomHaze = at(bottom: true);
  double strengthOf(WidgetTester tester, Finder haze) =>
      tester.widget<SystemBarHaze>(haze).strength;
  double strength(WidgetTester tester) => strengthOf(tester, haze);

  /// Both bars always match.
  Brightness? icons() {
    final style = SystemChrome.latestStyle!;
    expect(
      style.systemNavigationBarIconBrightness,
      style.statusBarIconBrightness,
    );
    return style.statusBarIconBrightness;
  }

  Future<void> start(
    WidgetTester tester,
    Brightness brightness, {
    double navigationBar = 48,
  }) async {
    final bars = FakeViewPadding(top: 30, bottom: navigationBar);
    tester.view
      ..padding = bars
      ..viewPadding = bars;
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
      tester.widget<SystemBarHaze>(haze).color,
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
    );

    await tester.drag(page, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(strength(tester), 0);
  });

  // Buttons, and the line for gestures.
  for (final height in [48.0, 16.0]) {
    testWidgets(
      'content dissolves behind a navigation bar of $height until the '
      'end of the page',
      (tester) async {
        await start(tester, Brightness.light, navigationBar: height);
        expect(strengthOf(tester, bottomHaze), 1);
        final rect = tester.getRect(bottomHaze);
        expect(rect.bottom, 891);
        expect(rect.width, 411);
        expect(rect.height, inInclusiveRange(height, height * 1.7));
        // The strongest blur is at the edge of the screen.
        final blurs = find.descendant(
          of: bottomHaze,
          matching: find.byType(BackdropFilter),
        );
        expect(tester.getRect(blurs.first).bottom, 891);
        expect(tester.getRect(blurs.last).top, rect.top);

        final page = find.byType(SingleChildScrollView).first;
        await tester.drag(page, const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(strengthOf(tester, bottomHaze), 0);
        expect(blurs, findsNothing);
      },
    );
  }

  testWidgets('it is there on pages with an app bar, but only at the bottom', (
    tester,
  ) async {
    await start(tester, Brightness.light);
    await tester.ensureVisible(find.text('Friday 25 Dec'));
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    expect(strengthOf(tester, bottomHaze), 1);
    expect(haze, findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 5000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(bottomHaze, findsOneWidget);
    expect(haze, findsNothing);
  });

  testWidgets('a navigation bar below the app keeps its own colours', (
    tester,
  ) async {
    await start(tester, Brightness.light, navigationBar: 0);
    final style = SystemChrome.latestStyle!;
    expect(style.systemNavigationBarColor, isNull);
    expect(style.systemNavigationBarIconBrightness, isNull);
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
