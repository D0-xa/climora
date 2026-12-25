import 'package:flutter_test/flutter_test.dart';

import 'package:climora/theme/weather_art.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('an alert shows its most telling tag', () {
    expect(alertIcon(['Coastal event', 'Flood']), Icons.flood);
    expect(alertIcon(['Wind', 'Snow/Ice']), Icons.ac_unit);
    expect(alertIcon(['Extreme high temperature']), Icons.thermostat);
    expect(alertIcon(['Extreme low temperature']), Icons.severe_cold);
    expect(alertIcon(['Marine event']), Icons.waves);
    expect(alertIcon(['Other dangers']), Icons.warning_amber);
    expect(alertIcon([]), Icons.warning_amber);
  });

  test('UV levels start where the World Health Organization says', () {
    expect(
      [0.0, 2.4, 2.5, 5.0, 6.0, 7.0, 8.0, 10.0, 11.0, 14.0].map(UvLevel.of),
      [
        UvLevel.low,
        UvLevel.low,
        UvLevel.moderate,
        UvLevel.moderate,
        UvLevel.high,
        UvLevel.high,
        UvLevel.veryHigh,
        UvLevel.veryHigh,
        UvLevel.extreme,
        UvLevel.extreme,
      ],
    );
  });
}
