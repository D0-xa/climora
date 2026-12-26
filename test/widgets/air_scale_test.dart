import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/models/air_quality.dart';
import 'package:climora/widgets/air_scale.dart';

void main() {
  setUp(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  Future<void> show(
    WidgetTester tester,
    AirLevel level, {
    double above = 0,
    bool still = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: above),
                AirScale(level),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  ShardKick kick(WidgetTester tester) =>
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<AirScalePainter>()
          .single
          .kick;

  /// Everything it goes through in the next 3 seconds.
  Future<List<ShardKick>> watch(WidgetTester tester) async {
    final kicks = <ShardKick>[];
    for (var i = 0; i < 190; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      kicks.add(kick(tester));
    }
    return kicks;
  }

  const rest = ShardKick();

  test('it shakes first, then springs out and swings back', () {
    ShardKick at(int ms) => ShardKick.at(Duration(milliseconds: ms));
    expect(at(0), rest);
    expect(at(300), rest);
    final end = ShardKick.duration.inMilliseconds;
    expect(at(end), rest);

    final all = [for (var ms = 0; ms <= end; ms += 4) at(ms)];
    final shaking = all.sublist(0, 280);
    expect(shaking.every((k) => k.growth == 0), isTrue);
    expect(shaking.any((k) => k.angle > 0.05), isTrue);
    expect(shaking.any((k) => k.angle < -0.05), isTrue);

    final growth = all.map((k) => k.growth);
    final most = growth.reduce((a, b) => a > b ? a : b);
    final least = growth.reduce((a, b) => a < b ? a : b);
    expect(most, inInclusiveRange(0.15, 0.3));
    // Swings past its size, but never smaller than the other shards.
    expect(least, lessThan(-0.05));
    expect(AirScale.selectedScale + least, greaterThan(1));

    // No visible jump at the end.
    expect(at(end - 4).growth.abs(), lessThan(0.005));
    expect(at(end - 4).angle.abs(), lessThan(0.001));
  });

  testWidgets('it plays once, when it can be seen', (tester) async {
    await show(tester, AirLevel.poor, above: 1000);
    expect((await watch(tester)).toSet(), {rest});

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -700),
    );
    expect((await watch(tester)).toSet().length, greaterThan(50));
    expect(kick(tester), rest);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 700));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -700),
    );
    expect((await watch(tester)).toSet(), {rest});
  });

  testWidgets('it plays again for another level', (tester) async {
    await show(tester, AirLevel.good);
    await tester.pumpAndSettle();
    await show(tester, AirLevel.fair);
    expect((await watch(tester)).toSet().length, greaterThan(50));
  });

  testWidgets('it stays still if animations are turned off', (tester) async {
    await show(tester, AirLevel.poor, still: true);
    expect((await watch(tester)).toSet(), {rest});
  });
}
