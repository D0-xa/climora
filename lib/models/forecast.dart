import 'package:flutter/foundation.dart';

import 'air_quality.dart';
import 'city.dart';
import 'next_hour.dart';
import 'place_clock.dart';
import 'weather_alert.dart';

// These models hold raw values in one set of units: °C, m/s, hPa and mm.
// Widgets format them with `WeatherFormat`, so changing units never refetches.
//
// Every DateTime here is the wall-clock time at the forecast's location. See
// [PlaceClock].

/// What the sky is doing.
@immutable
class SkyCondition {
  const SkyCondition({
    required this.id,
    required this.description,
    required this.icon,
  });

  /// OpenWeather condition code, such as 500 for light rain.
  final int id;

  /// In English. `AppText.sky` has the one to show.
  final String description;

  /// OpenWeather icon code, such as `10d`.
  final String icon;
}

/// The readings shown on the condition cards, for now or for a whole day.
@immutable
class Conditions {
  const Conditions({
    required this.windSpeed,
    required this.windDegrees,
    required this.humidity,
    required this.dewPoint,
    required this.uvi,
    required this.pressure,
    this.sunrise,
    this.sunset,
    this.moonPhase,
  });

  final double windSpeed;

  /// Where the wind comes from, clockwise from north.
  final double windDegrees;
  final double humidity;
  final double dewPoint;
  final double uvi;
  final double pressure;

  /// Null in polar regions while the sun stays up or down all day.
  final DateTime? sunrise;
  final DateTime? sunset;

  /// From 0 at new moon through 0.5 at full moon to 1 at the next new moon.
  final double? moonPhase;
}

@immutable
class CurrentWeather {
  const CurrentWeather({
    required this.temp,
    required this.feelsLike,
    required this.sky,
    required this.conditions,
  });

  final double temp;
  final double feelsLike;
  final SkyCondition sky;
  final Conditions conditions;
}

@immutable
class HourWeather {
  const HourWeather({
    required this.time,
    required this.temp,
    required this.pop,
    required this.sky,
    required this.windSpeed,
    required this.windDegrees,
    required this.humidity,
    required this.precipitation,
  });

  final DateTime time;
  final double temp;

  /// Probability of precipitation, from 0 to 1.
  final double pop;
  final SkyCondition sky;
  final double windSpeed;
  final double windDegrees;
  final double humidity;

  /// Rain and snow together, in mm.
  final double precipitation;
}

@immutable
class DayWeather {
  const DayWeather({
    required this.date,
    required this.max,
    required this.min,
    required this.pop,
    required this.summary,
    required this.sky,
    required this.conditions,
    required this.precipitation,
    this.hours = const [],
  });

  final DateTime date;
  final double max;
  final double min;
  final double pop;
  final String summary;
  final SkyCondition sky;
  final Conditions conditions;

  /// Rain and snow together, in mm.
  final double precipitation;

  /// Empty for the later days, which have no hourly forecast.
  final List<HourWeather> hours;
}

@immutable
class Forecast {
  const Forecast({
    required this.city,
    required this.current,
    required this.days,
    required this.clock,
    required this.fetchedAt,
    this.air = const [],
    this.alerts = const [],
    this.minutes = const [],
    this.minutesKind = PrecipitationKind.rain,
  });

  final City city;
  final CurrentWeather current;

  Forecast withCity(City city) => Forecast(
    city: city,
    current: current,
    days: days,
    clock: clock,
    fetchedAt: fetchedAt,
    air: air,
    alerts: alerts,
    minutes: minutes,
    minutesKind: minutesKind,
  );

  /// Starts with today, whose hours are the next 24 rather than the calendar
  /// day.
  final List<DayWeather> days;
  final PlaceClock clock;
  final DateTime fetchedAt;

  /// Whether the sun is down. [now] must be the local time at the place.
  ///
  /// The last sunrise or sunset decides, whichever day it belongs to. That stays
  /// right without a refresh, and where the sun sets after midnight.
  bool isNightAt(DateTime now) {
    final changes = [
      for (final DayWeather(:conditions) in days) ...[
        if (conditions.sunrise case final time?) (time: time, isNight: false),
        if (conditions.sunset case final time?) (time: time, isNight: true),
      ],
    ]..sort((a, b) => a.time.compareTo(b.time));

    if (changes.isEmpty) {
      // The sun stays up or down for days, which only depends on the season.
      // OpenWeather's own day and night icons are wrong there.
      final isNorthernSummer =
          now.isAfter(DateTime.utc(now.year, 3, 20)) &&
          now.isBefore(DateTime.utc(now.year, 9, 23));
      return (city.lat > 0) != isNorthernSummer;
    }
    final past = changes.where((change) => !change.time.isAfter(now));
    return past.isEmpty ? !changes.first.isNight : past.last.isNight;
  }

  /// Hour by hour, or empty if it couldn't be loaded. Read it with [airFrom].
  final List<AirQuality> air;

  /// The air from the current hour on. [now] must be the local time at the place.
  List<AirQuality> airFrom(DateTime now) => [
    for (final hour in air)
      if (hour.time.add(const Duration(hours: 1)).isAfter(now)) hour,
  ];

  /// Soonest first. Use [alertsAt] to leave out those that are over.
  final List<WeatherAlert> alerts;

  /// The alerts that are in force or still to come. [now] must be the local time
  /// at the place.
  List<WeatherAlert> alertsAt(DateTime now) => [
    for (final alert in alerts)
      if (alert.end.isAfter(now)) alert,
  ];

  /// Rain and snow in mm per hour, for each minute after [fetchedAt]. Empty where
  /// OpenWeather doesn't have it. Read it with [nextHourAt].
  final List<double> minutes;
  final PrecipitationKind minutesKind;

  /// What is left of [minutes] at this [age], if any of it is rain or snow.
  ///
  /// By age rather than time, so a phone clock that is off doesn't matter.
  NextHour? nextHourAt(Duration age) => NextHour.of(
    minutes.skip(age.inMinutes.clamp(0, minutes.length)).toList(),
    minutesKind,
  );
}

/// The short summary shown for a city in the search list.
@immutable
class CityWeather {
  const CityWeather({required this.city, required this.temp, required this.sky});

  final City city;
  final double temp;
  final SkyCondition sky;
}
