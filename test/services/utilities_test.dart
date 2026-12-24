import 'package:flutter_test/flutter_test.dart';

import 'package:climora/services/models.dart' show TempUnits;
import 'package:climora/services/utilities.dart';

void main() {
  group('formatTemperature', () {
    test('rounds to the nearest degree', () {
      expect(formatTemperature(21.4), '21°');
      expect(formatTemperature(21.5), '22°');
      expect(formatTemperature(-3.6), '-4°');
      expect(formatTemperature(7), '7°');
    });
  });

  group('formatPerRain', () {
    test('rounds down to the nearest ten percent', () {
      expect(formatPerRain(0), '0%');
      expect(formatPerRain(0.09), '0%');
      expect(formatPerRain(0.47), '40%');
      expect(formatPerRain(1), '100%');
    });
  });

  group('metric', () {
    setUp(() => kUnit = TempUnits.metric);

    test('wind speed is converted from m/s to km/h', () {
      expect(formatWindSpeed(0), '0');
      expect(formatWindSpeed(10), '36');
    });

    test('wind speed comment uses km/h thresholds', () {
      expect(windSpeedComment(1), 'Calm');
      expect(windSpeedComment(5), 'Light');
      expect(windSpeedComment(10), 'Moderate');
      expect(windSpeedComment(15), 'Strong');
      expect(windSpeedComment(20), 'Storm');
      expect(windSpeedComment(30), 'Severe');
    });

    test('pressure is shown in mBar with a thousands separator', () {
      expect(formatPressure(1013), '1,013');
      expect(formatPressure(998), '998');
    });

    test('rain is shown in mm', () {
      expect(formatPrecipitation(0), '0.0');
      expect(formatPrecipitation(2.54), '2.5');
    });
  });

  group('imperial', () {
    setUp(() => kUnit = TempUnits.imperial);

    test('wind speed is already in mph', () {
      expect(formatWindSpeed(10.9), '10');
    });

    test('wind speed comment converts mph to km/h', () {
      expect(windSpeedComment(3), 'Calm');
      expect(windSpeedComment(10), 'Light');
      expect(windSpeedComment(20), 'Moderate');
    });

    test('pressure is converted to inHg', () {
      expect(formatPressure(1013), '29.91');
    });

    test('rain is converted from mm to inches', () {
      expect(formatPrecipitation(0), '0.00');
      expect(formatPrecipitation(25.4), '1.00');
    });
  });

  test('formatPressure updates the gauge level', () {
    kUnit = TempUnits.metric;
    formatPressure(900);
    expect(pressureLevel, 0.5);
    formatPressure(2000);
    expect(pressureLevel, 1);
  });
}
