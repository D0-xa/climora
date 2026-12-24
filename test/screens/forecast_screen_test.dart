import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sugar/sugar.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/screens/forecast_screen.dart';
import 'package:climora/services/models.dart';
import 'package:climora/services/utilities.dart';

const _days = 8;

// Every day gets its own values, so a mixed-up day or value cannot pass.
String _high(int day) => '${30 + day}°';
String _low(int day) => '${10 + day}°';

DailyForecast _forecast(int day) {
  // Like the real data, only the first 4 days have hourly forecasts.
  final hasHourly = day < 4;

  return DailyForecast(
    abbrdate: 'Day $day',
    date: 'Date $day',
    day: 'Day $day',
    pop: 0,
    summary: 'Summary $day',
    tempDetails: CurrentForecast(
      max: _high(day),
      min: _low(day),
      icon: 'assets/icons/01d.png',
      description: 'Clear sky',
      color: const [Colors.white, Colors.black],
    ),
    condition: const Condition(
      windSpeed: '10',
      speedDescription: 'Light',
      windDirection: 'From north',
      windIllustration: [
        'assets/images/light.png',
        'assets/images/light_dark.png',
      ],
      degrees: 0,
      humidity: 50,
      dewPoint: '9°',
      uvi: '3',
      uvDescription: 'Moderate',
      uvColor: Colors.yellow,
      sunrise: '06:00',
      sunset: '18:00',
    ),
    hourly:
        hasHourly
            ? List.generate(
              24,
              (_) => const HourlyForecast(
                temp: '20°',
                pop: 0,
                icon: 'assets/icons/01d.png',
                time: '12:00',
              ),
            )
            : null,
    details:
        hasHourly
            ? HourlyDetails(
              amount: '0.0',
              high: '10',
              description: 'Light',
              average: 50,
              conditionDetails: List.generate(
                24,
                (_) => const ConditionDetails(
                  time: '12:00',
                  volume: 0,
                  pop: 0,
                  degrees: 0,
                  speed: '10',
                  illustration: [
                    'assets/images/light.png',
                    'assets/images/light_dark.png',
                  ],
                  percent: 50,
                ),
              ),
            )
            : null,
  );
}

Future<void> _pumpScreen(WidgetTester tester, {int initialIndex = 0}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ForecastScreen(
        initialIndex: initialIndex,
        weather: Weather(
          queryState: QueryState.success,
          unit: TempUnits.metric,
          dailyForecasts: List.generate(_days, _forecast),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // These globals are normally set by MyApp.build and the weather fetch.
    darkMode = false;
    fontScale = 1.0;
    deviceWidth = 800;
    kUnit = TempUnits.metric;
    kTimezone = Timezone('UTC');
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('each day tab shows its high and low', (tester) async {
    await _pumpScreen(tester);

    final tabs = find.byType(Tab, skipOffstage: false);
    expect(tabs, findsNWidgets(_days));

    for (var day = 0; day < _days; day++) {
      expect(
        find.descendant(
          of: tabs.at(day),
          matching: find.text(
            '${_high(day)}/${_low(day)}',
            findRichText: true,
            skipOffstage: false,
          ),
          skipOffstage: false,
        ),
        findsOneWidget,
        reason: 'tab $day',
      );
    }
  });

  testWidgets('a day without hourly data still opens', (tester) async {
    await _pumpScreen(tester, initialIndex: 5);

    expect(find.text('Date 5'), findsOneWidget);
    expect(find.text('Hourly forecast'), findsNothing);
    expect(find.text('Hourly details'), findsNothing);
  });
}
