import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/soft_change.dart';

void main() {
  const boundary = Key('all');

  Future<void> show(WidgetTester tester, Color color, {Object? value}) =>
      tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: boundary,
            child: SizedBox.square(
              dimension: 40,
              child: SoftChange(
                value: value ?? color,
                child: ColoredBox(color: color),
              ),
            ),
          ),
        ),
      );

  Future<int> redOf(WidgetTester tester) async {
    final render = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundary),
    );
    final pixels = await tester.runAsync(() async {
      final image = await render.toImage();
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final at = (20 * image.width + 20) * 4;
      final red = data!.getUint8(at);
      image.dispose();
      return red;
    });
    return pixels!;
  }

  const red = Color(0xffff0000);
  const black = Color(0xff000000);

  testWidgets('fades from the old look to the new one', (tester) async {
    await show(tester, red);
    await show(tester, black);
    expect(await redOf(tester), greaterThan(250));
    await tester.pump(const Duration(milliseconds: 300));
    expect(await redOf(tester), inInclusiveRange(100, 155));

    // Another change halfway goes on from there.
    await show(tester, red);
    expect(await redOf(tester), inInclusiveRange(100, 155));
    await tester.pumpAndSettle();
    expect(await redOf(tester), 255);
  });

  testWidgets('does not fade without a new value', (tester) async {
    await show(tester, red, value: 1);
    await show(tester, black, value: 1);
    expect(await redOf(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
