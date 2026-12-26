import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/unfold.dart';

void main() {
  final scroll = ScrollController();

  Future<void> show(WidgetTester tester, {required bool card}) =>
      tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(height: 100),
                Unfold(
                  gap: 20,
                  child: card ? const SizedBox(height: 80, width: 50) : null,
                ),
                const Text('below'),
                const SizedBox(height: 3000),
              ],
            ),
          ),
        ),
      );

  double below(WidgetTester tester) => tester.getTopLeft(find.text('below')).dy;

  testWidgets('a card is simply there the first time', (tester) async {
    await show(tester, card: true);
    expect(below(tester), 200);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a card that comes or goes moves the rest gradually', (
    tester,
  ) async {
    await show(tester, card: false);
    expect(below(tester), 100);
    await show(tester, card: true);
    expect(below(tester), 100);
    await tester.pump(const Duration(milliseconds: 300));
    expect(below(tester), inExclusiveRange(110, 190));
    await tester.pumpAndSettle();
    expect(below(tester), 200);

    await show(tester, card: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(below(tester), inExclusiveRange(110, 190));
    await tester.pumpAndSettle();
    expect(below(tester), 100);
  });

  testWidgets('what the user looks at stays where it is', (tester) async {
    await show(tester, card: false);
    scroll.jumpTo(500);
    await tester.pump();
    final before = below(tester);
    for (final (card, offset) in [(true, 600.0), (false, 500.0)]) {
      await show(tester, card: card);
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(below(tester), moreOrLessEquals(before));
      }
      expect(scroll.offset, moreOrLessEquals(offset));
    }
  });
}
