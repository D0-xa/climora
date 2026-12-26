import 'package:climora/models/air_quality.dart';

/// Based on the British government's advice, which has fewer levels:
/// https://www.gov.uk/government/publications/health-effects-of-air-pollution
String adviceFor(AirLevel level) => switch (level) {
  AirLevel.good => 'Enjoy your usual activities outside',
  AirLevel.fair => 'Fine for almost everyone',
  AirLevel.moderate =>
    'Fine for most people. If you have lung or heart problems, take it easier '
        'if you feel symptoms',
  AirLevel.poor =>
    'Take it easier outside if you have lung or heart problems, or if you '
        'start coughing or feel discomfort',
  AirLevel.veryPoor =>
    'Spend less time outside, and avoid hard exercise if you are older or '
        'have lung or heart problems',
};

/// What is mostly behind the level, or null when the air is good.
String? describeCause(AirQuality air) => switch (air.cause) {
  final cause? => 'Mostly ${cause.label.toLowerCase()} (${cause.symbol})',
  null => null,
};

/// For screen readers, without the symbols, which they read letter by letter.
List<String> describeAir(AirQuality air) => [
  '${air.level.number} out of ${AirLevel.values.length}',
  air.level.label,
  if (air.cause case final cause?) 'Mostly ${cause.label.toLowerCase()}',
  adviceFor(air.level),
];

/// A slice of the wheel, for screen readers.
String describeSlice(AirQuality air, AirLevel level) {
  final count = air.pollutantsAt(level).length;
  final progress = air.progressAt(level);
  if (progress == null) return '${level.label}, nothing in the air';
  return [
    level.label,
    count == 1 ? '1 pollutant' : '$count pollutants',
    // Nothing comes after the last level.
    if (level != AirLevel.values.last)
      '${(progress * 100).round()}% of the way to '
          '${AirLevel.values[level.index + 1].label.toLowerCase()}',
  ].join(', ');
}

String formatAmount(double amount) =>
    '${amount < 10 ? amount.toStringAsFixed(1) : amount.round()} µg/m³';
