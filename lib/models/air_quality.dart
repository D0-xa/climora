import 'package:flutter/foundation.dart';

/// OpenWeather's own scale, from 1 to 5. Other apps use other scales, so the
/// number always goes with its name.
enum AirLevel {
  good('Good'),
  fair('Fair'),
  moderate('Moderate'),
  poor('Poor'),
  veryPoor('Very poor');

  const AirLevel(this.label);

  final String label;

  int get number => index + 1;
}

/// The pollutants that decide the level.
enum Pollutant {
  fineDust('Fine dust', 'PM2.5', 'pm2_5', [10, 25, 50, 75]),
  dust('Dust', 'PM10', 'pm10', [20, 50, 100, 200]),
  ozone('Ozone', 'O₃', 'o3', [60, 100, 140, 180]),
  nitrogenDioxide('Nitrogen dioxide', 'NO₂', 'no2', [40, 70, 150, 200]),
  sulphurDioxide('Sulphur dioxide', 'SO₂', 'so2', [20, 80, 250, 350]),
  carbonMonoxide('Carbon monoxide', 'CO', 'co', [4400, 9400, 12400, 15400]);

  const Pollutant(this.label, this.symbol, this.key, this._limits);

  final String label;
  final String symbol;

  /// OpenWeather's name for it.
  final String key;

  /// Where each level after [AirLevel.good] starts, in µg/m³.
  /// https://openweathermap.org/api/air-pollution
  final List<double> _limits;

  AirLevel levelOf(double amount) =>
      AirLevel.values[_limits.where((limit) => amount >= limit).length];

  /// How far [amount] is through its level, from 0 to 1. The last level has no
  /// end, so it counts as full at twice the amount where it starts.
  double progressOf(double amount) =>
      (_rank(amount) - levelOf(amount).index).clamp(0, 1);

  /// How far [amount] is up the scale, for comparing one pollutant with another.
  double _rank(double amount) {
    final level = levelOf(amount).index;
    final from = level == 0 ? 0 : _limits[level - 1];
    final to = level < _limits.length ? _limits[level] : 2 * _limits.last;
    return level + (amount - from) / (to - from);
  }
}

/// The air during one hour.
@immutable
class AirQuality {
  const AirQuality({
    required this.time,
    required this.level,
    required this.amounts,
  });

  /// When the hour starts, as the wall-clock time at the place.
  final DateTime time;
  final AirLevel level;

  /// In µg/m³. One that OpenWeather left out is not in it.
  final Map<Pollutant, double> amounts;

  /// The worst first, each on its own scale.
  List<Pollutant> get worstFirst =>
      amounts.keys.toList()
        ..sort((a, b) => b._rank(amounts[b]!).compareTo(a._rank(amounts[a]!)));

  /// Those at [level], the worst first.
  List<Pollutant> pollutantsAt(AirLevel level) => [
    for (final pollutant in worstFirst)
      if (pollutant.levelOf(amounts[pollutant]!) == level) pollutant,
  ];

  /// How far the worst pollutant at [level] is towards the next one, from 0 to 1,
  /// or null if there is none.
  double? progressAt(AirLevel level) {
    final worst = pollutantsAt(level).firstOrNull;
    return worst?.progressOf(amounts[worst]!);
  }

  /// The one mostly behind the level, or null when the air is good.
  Pollutant? get cause =>
      level == AirLevel.good || amounts.isEmpty ? null : worstFirst.first;
}
