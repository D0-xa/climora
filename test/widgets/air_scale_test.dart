import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/models/air_quality.dart';
import 'package:climora/widgets/air_scale.dart';

void main() {
  setUp(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  Future<void> show(WidgetTester tester, AirLevel level) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: AirScale(level))));

  List<double> sizes(WidgetTester tester) => [
    for (final paint in tester.widgetList<CustomPaint>(
      find.byType(CustomPaint),
    ))
      if (paint.painter case final AirScalePainter painter) ...painter.scales,
  ];

  testWidgets('the shards bounce in, and the current one stays larger', (
    tester,
  ) async {
    await show(tester, AirLevel.poor);
    expect(sizes(tester), everyElement(lessThan(1)));

    var largest = 0.0;
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final size = sizes(tester)[AirLevel.poor.index];
      if (size > largest) largest = size;
    }
    // Past its final size, and back.
    expect(largest, greaterThan(AirScale.selectedScale + 0.05));
    expect(sizes(tester), [1, 1, 1, AirScale.selectedScale, 1]);
  });

  testWidgets('another level swaps the larger shard', (tester) async {
    await show(tester, AirLevel.good);
    await tester.pumpAndSettle();
    await show(tester, AirLevel.fair);
    await tester.pumpAndSettle();
    expect(sizes(tester), [1, AirScale.selectedScale, 1, 1, 1]);
  });
}
