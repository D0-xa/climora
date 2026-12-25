import 'package:flutter/foundation.dart';

enum TemperatureUnit { celsius, fahrenheit }

enum WindUnit { kmh, mph, metresPerSecond, knots }

enum PressureUnit { mbar, inHg, mmHg }

enum PrecipitationUnit { mm, inches }

/// How the user wants to read each kind of value.
@immutable
class Units {
  const Units({
    this.temperature = TemperatureUnit.celsius,
    this.wind = WindUnit.kmh,
    this.pressure = PressureUnit.mbar,
    this.precipitation = PrecipitationUnit.mm,
  });

  static const metric = Units();
  static const imperial = Units(
    temperature: TemperatureUnit.fahrenheit,
    wind: WindUnit.mph,
    pressure: PressureUnit.inHg,
    precipitation: PrecipitationUnit.inches,
  );

  final TemperatureUnit temperature;
  final WindUnit wind;
  final PressureUnit pressure;
  final PrecipitationUnit precipitation;

  Units copyWith({
    TemperatureUnit? temperature,
    WindUnit? wind,
    PressureUnit? pressure,
    PrecipitationUnit? precipitation,
  }) => Units(
    temperature: temperature ?? this.temperature,
    wind: wind ?? this.wind,
    pressure: pressure ?? this.pressure,
    precipitation: precipitation ?? this.precipitation,
  );

  @override
  bool operator ==(Object other) =>
      other is Units &&
      temperature == other.temperature &&
      wind == other.wind &&
      pressure == other.pressure &&
      precipitation == other.precipitation;

  @override
  int get hashCode => Object.hash(temperature, wind, pressure, precipitation);
}

enum ThemeChoice { device, light, dark }

enum ClockChoice { device, twelveHour, twentyFourHour }
