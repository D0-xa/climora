import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/services/utilities.dart';
import 'package:climora/widgets/settings.dart';

void main() {
  setUp(() async {
    // In-memory box: real file writes never finish under testWidgets' fake clock.
    final box = await Hive.openBox('weather', bytes: Uint8List(0));
    await box.put('unit', 'metric');
    deviceWidth = 400;
    fontScale = 1.0;
  });

  tearDown(Hive.close);

  for (final dark in [false, true]) {
    testWidgets('opens without errors (dark: $dark)', (tester) async {
      darkMode = dark;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData(),
          home: const Scaffold(body: SettingsDialog()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Temperature units'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('choosing Fahrenheit saves the unit', (tester) async {
    darkMode = false;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SettingsDialog())),
    );
    await tester.tap(find.text('Temperature units'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fahrenheit'));
    await tester.pumpAndSettle();

    expect(Hive.box('weather').get('unit'), 'imperial');
    expect(tester.takeException(), isNull);
  });
}
