import 'package:climora/models/air_quality.dart';
import 'package:climora/models/place_clock.dart';

import 'open_weather_api.dart' show Json;

/// Reads the hourly air quality. An hour that can't be read is skipped, because
/// it must never stop the forecast.
List<AirQuality> parseAir(Json? json, PlaceClock clock) => [
  if (json?['list'] case final List<dynamic> hours)
    for (final hour in hours)
      if (hour case {
        'dt': final int time,
        'main': {'aqi': final int number},
        'components': final Json amounts,
      } when number >= 1 && number <= AirLevel.values.length)
        AirQuality(
          time: clock.fromUnix(time),
          level: AirLevel.values[number - 1],
          amounts: {
            for (final pollutant in Pollutant.values)
              if (amounts[pollutant.key] case final num amount)
                pollutant: amount.toDouble(),
          },
        ),
];
