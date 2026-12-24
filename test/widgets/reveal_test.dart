import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/widgets/reveal.dart';

void main() {
  setUp(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  late double shown;
  final scroll = ScrollController();

  /// The gauge starts out of sight when [above] is taller than the screen.
  Future<void> show(
    WidgetTester tester,
    double value, {
    double above = 0,
    double? period,
  }) => tester.pumpWidget(
    MaterialApp(
      home: SingleChildScrollView(
        controller: scroll,
        child: Column(
          children: [
            SizedBox(height: above),
            Reveal(
              values: [value],
              period: period,
              builder: (_, values) {
                shown = values.single;
                return const SizedBox(width: 50, height: 50);
              },
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    ),
  );

  testWidgets('moves from the old value to the new one, not from zero', (
    tester,
  ) async {
    await show(tester, 0.4);
    expect(shown, 0);
    await tester.pumpAndSettle();
    expect(shown, 0.4);

    await show(tester, 0.8);
    expect(shown, 0.4);
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown, inExclusiveRange(0.4, 0.8));
    await tester.pumpAndSettle();
    expect(shown, 0.8);
  });

  testWidgets('a change while out of sight waits until it can be seen', (
    tester,
  ) async {
    await show(tester, 0.4, above: 1000);
    scroll.jumpTo(800);
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pumpAndSettle();

    await show(tester, 0.8, above: 1000);
    await tester.pumpAndSettle();
    expect(shown, 0.4);

    scroll.jumpTo(800);
    await tester.pumpAndSettle();
    expect(shown, 0.8);
  });

  testWidgets('a change halfway carries on from where it is', (tester) async {
    await show(tester, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final halfway = shown;
    expect(halfway, inExclusiveRange(0, 1));

    await show(tester, 0);
    expect(shown, closeTo(halfway, 0.001));
    await tester.pumpAndSettle();
    expect(shown, 0);
  });

  testWidgets('directions turn the short way round', (tester) async {
    await show(tester, 350, period: 360);
    await tester.pumpAndSettle();
    final before = shown;
    await show(tester, 10, period: 360);
    await tester.pumpAndSettle();
    expect(shown - before, 20);
  });
}
