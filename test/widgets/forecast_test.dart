import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/services/models.dart';
import 'package:climora/services/utilities.dart';
import 'package:climora/widgets/forecast.dart';
import 'package:climora/widgets/settings.dart';

void main() {
  late int refreshes;
  late SearchController controller;

  setUp(() async {
    // In-memory box: real file writes never finish under testWidgets' fake clock.
    final box = await Hive.openBox('weather', bytes: Uint8List(0));
    await box.put('unit', 'metric');
    kUnit = TempUnits.metric;
    darkMode = false;
    fontScale = 1.0;
    deviceWidth = 800;
    refreshes = 0;
    controller = SearchController();
  });

  tearDown(() async {
    controller.dispose();
    await Hive.close();
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Forecast(
              location: 'London',
              currentCity: null,
              controller: controller,
              usePrecise: () async => true,
              handleSelection: ({City? selectedCity}) => refreshes++,
              forecast: const CurrentForecast(
                temp: '20°',
                max: '25°',
                min: '15°',
                feelsLike: '19°',
                icon: 'assets/icons/01d.png',
                description: 'Clear sky',
                color: [Colors.white, Colors.black],
                image: [
                  'assets/images/Clear.jpg',
                  'assets/images/Clear_dark.jpg',
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CircleAvatar));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsDialog), findsOneWidget);
  }

  Future<void> chooseFahrenheit(WidgetTester tester) async {
    await tester.tap(find.text('Temperature units'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fahrenheit'));
    await tester.pumpAndSettle();
  }

  final waysToClose = <String, Future<void> Function(WidgetTester)>{
    'the close button': (tester) => tester.tap(find.byIcon(Icons.close)),
    'a tap outside': (tester) => tester.tapAt(const Offset(5, 595)),
    'the back button': (tester) => tester.binding.handlePopRoute(),
    'collapsing the unit options':
        (tester) => tester.tap(find.text('Temperature units')),
  };

  waysToClose.forEach((name, close) {
    testWidgets('refreshes after a unit change closed with $name', (
      tester,
    ) async {
      await openSettings(tester);
      await chooseFahrenheit(tester);
      await close(tester);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsDialog), findsNothing);
      expect(refreshes, 1);
    });
  });

  testWidgets('does not refresh when the unit is unchanged', (tester) async {
    await openSettings(tester);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsDialog), findsNothing);
    expect(refreshes, 0);
  });
}
