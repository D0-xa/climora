import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/next_hour.dart';
import 'package:climora/models/place_clock.dart';

import 'air_parser.dart';
import 'alert_parser.dart';
import 'open_weather_api.dart' show Json;

/// Builds a [Forecast] from the One Call response, plus the longer hourly
/// forecast when it is available.
///
/// OpenWeather leaves out anything that isn't happening, such as rain on a dry
/// day, so only the temperature and sky are required. Throws a
/// [FormatException] without those.
///
/// For a saved forecast, pass [now] to leave out the hours and days that have
/// passed since. A new one is never trimmed, as the phone's clock may be wrong.
Forecast parseForecast({
  required City city,
  required Json oneCall,
  required Json? hourly,
  required DateTime fetchedAt,
  Json? air,
  DateTime? now,
}) {
  final current = _object(oneCall, 'current');
  final clock = PlaceClock(
    timezone: oneCall['timezone'] as String? ?? '',
    offset: Duration(seconds: _optional(oneCall, 'timezone_offset').toInt()),
    at: _fromUnix(_unix(current, 'dt')),
  );

  // Both sources cover the first two days. One Call is added last so that it
  // wins, because it also has the current hour.
  final hoursByTime = <int, HourWeather>{
    for (final hour in _list(hourly ?? const {}, 'list'))
      _unix(hour, 'dt'): _parseForecastHour(hour, clock),
    for (final hour in _list(oneCall, 'hourly'))
      _unix(hour, 'dt'): _parseOneCallHour(hour, clock),
  };
  final hours = [
    for (final time in hoursByTime.keys.toList()..sort())
      if (now == null || now.isBefore(_fromUnix(time + 3600)))
        hoursByTime[time]!,
  ];

  final today = now == null ? null : clock.local(now);
  final days = [
    for (final day in _list(oneCall, 'daily'))
      if (today == null || !_isDayBefore(clock.fromUnix(_unix(day, 'dt')), today))
        day,
  ];
  if (days.isEmpty) throw const FormatException('No daily forecast');

  return Forecast(
    city: city,
    clock: clock,
    fetchedAt: fetchedAt,
    current: CurrentWeather(
      temp: _required(current, 'temp'),
      feelsLike: _optional(current, 'feels_like', _required(current, 'temp')),
      sky: parseSky(current),
      conditions: _parseConditions({
        ...current,
        // Only sent for days.
        'moon_phase': days.first['moon_phase'],
        // The day also has the sun times, and unlike these they are today's even
        // when the forecast was fetched yesterday.
        if (now != null) ...{
          'sunrise': days.first['sunrise'],
          'sunset': days.first['sunset'],
        },
      }, clock),
    ),
    days: [
      for (final (i, day) in days.indexed)
        _parseDay(
          day,
          clock,
          (date) => i == 0 ? hours.take(24).toList() : _hoursOn(date, hours),
        ),
    ],
    air: parseAir(air, clock),
    alerts: parseAlerts(oneCall['alerts'], clock),
    minutes: _parseMinutes(oneCall),
    minutesKind: _kindOf([current, ..._list(oneCall, 'hourly').take(2)]),
  );
}

CityWeather parseCityWeather(City city, Json current) => CityWeather(
  city: city,
  temp: _required(_object(current, 'main'), 'temp'),
  sky: parseSky(current),
);

/// The languages to keep names of places in. English is the usual name.
final _languages = {
  for (final language in AppLanguage.values)
    if (language != AppLanguage.english) language.code,
}.nonNulls.toSet();

/// Returns null for a place without a name or coordinates.
City? parseCity(Json place) {
  if (place case {
    'name': final String name,
    'lat': final num lat,
    'lon': final num lon,
  }) {
    return City(
      name: name,
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      state: place['state'] as String?,
      country: place['country'] as String?,
      names: {
        if (place['local_names'] case final Json names)
          for (final MapEntry(:key, :value) in names.entries)
            if (_languages.contains(key) && value is String && value != '')
              key: value,
      },
    );
  }
  return null;
}

SkyCondition parseSky(Json data) {
  final entries = _list(data, 'weather');
  if (entries.isEmpty) throw const FormatException('No weather condition');

  // There can be several. The first is the primary one.
  final sky = entries.first;
  return SkyCondition(
    id: _required(sky, 'id').toInt(),
    description: _capitalize(sky['description'] as String? ?? ''),
    icon: sky['icon'] as String? ?? '03d',
  );
}

/// The hours that fall on [date], or none if the forecast ends before that day
/// does. Grouping by date rather than position keeps days right just before
/// midnight, when the hourly forecast already starts on the next day.
List<HourWeather> _hoursOn(DateTime date, List<HourWeather> hours) {
  final onDate = [
    for (final hour in hours)
      if (hour.time.year == date.year &&
          hour.time.month == date.month &&
          hour.time.day == date.day)
        hour,
  ];
  return onDate.isNotEmpty && onDate.last.time.hour == 23 ? onDate : const [];
}

DayWeather _parseDay(
  Json day,
  PlaceClock clock,
  List<HourWeather> Function(DateTime date) hoursOn,
) {
  final date = clock.fromUnix(_unix(day, 'dt'));
  final temp = _object(day, 'temp');

  return DayWeather(
    date: date,
    max: _required(temp, 'max'),
    min: _required(temp, 'min'),
    pop: _optional(day, 'pop'),
    summary: _capitalize(day['summary'] as String? ?? ''),
    sky: parseSky(day),
    conditions: _parseConditions(day, clock),
    precipitation: _optional(day, 'rain') + _optional(day, 'snow'),
    hours: hoursOn(date),
  );
}

Conditions _parseConditions(Json data, PlaceClock clock) => Conditions(
  windSpeed: _optional(data, 'wind_speed'),
  windDegrees: _optional(data, 'wind_deg'),
  humidity: _optional(data, 'humidity'),
  dewPoint: _optional(data, 'dew_point'),
  uvi: _optional(data, 'uvi'),
  pressure: _optional(data, 'pressure'),
  sunrise: _sunTime(data, 'sunrise', clock),
  sunset: _sunTime(data, 'sunset', clock),
  moonPhase: (data['moon_phase'] as num?)?.toDouble(),
);

/// In polar regions the sun can stay up or down all day. OpenWeather then
/// leaves the time out of `current`, but sends 0 in `daily`.
DateTime? _sunTime(Json data, String key, PlaceClock clock) {
  final seconds = _optional(data, key).toInt();
  return seconds == 0 ? null : clock.fromUnix(seconds);
}

HourWeather _parseOneCallHour(Json hour, PlaceClock clock) => HourWeather(
  time: clock.fromUnix(_unix(hour, 'dt')),
  temp: _required(hour, 'temp'),
  pop: _optional(hour, 'pop'),
  sky: parseSky(hour),
  windSpeed: _optional(hour, 'wind_speed'),
  windDegrees: _optional(hour, 'wind_deg'),
  humidity: _optional(hour, 'humidity'),
  precipitation: _hourlyPrecipitation(hour),
);

HourWeather _parseForecastHour(Json hour, PlaceClock clock) {
  final main = _object(hour, 'main');
  final wind = hour['wind'] as Json? ?? const {};

  return HourWeather(
    time: clock.fromUnix(_unix(hour, 'dt')),
    temp: _required(main, 'temp'),
    pop: _optional(hour, 'pop'),
    sky: parseSky(hour),
    windSpeed: _optional(wind, 'speed'),
    windDegrees: _optional(wind, 'deg'),
    humidity: _optional(main, 'humidity'),
    precipitation: _hourlyPrecipitation(hour),
  );
}

/// One amount per minute, or none at all if any is missing: without it, the ones
/// after it would be a minute off.
List<double> _parseMinutes(Json oneCall) {
  final minutes = [
    for (final minute in _list(oneCall, 'minutely'))
      if (minute['precipitation'] case final num amount) amount.toDouble(),
  ];
  return switch (oneCall['minutely']) {
    final List<dynamic> all when all.length == minutes.length => minutes,
    _ => const [],
  };
}

/// Whether it rains or snows, which the minutes don't say. The first of [times]
/// that has either decides.
PrecipitationKind _kindOf(List<Json> times) {
  for (final time in times) {
    switch ((time['rain'] != null, time['snow'] != null)) {
      case (true, true):
        return PrecipitationKind.both;
      case (true, false):
        return PrecipitationKind.rain;
      case (false, true):
        return PrecipitationKind.snow;
      case (false, false):
        continue;
    }
  }
  return _optional(times.first, 'temp') > 0
      ? PrecipitationKind.rain
      : PrecipitationKind.snow;
}

double _hourlyPrecipitation(Json hour) =>
    _optional(hour['rain'] as Json? ?? const {}, '1h') +
    _optional(hour['snow'] as Json? ?? const {}, '1h');

String _capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

DateTime _fromUnix(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);

/// Both must be local to the same place.
bool _isDayBefore(DateTime time, DateTime day) =>
    time.isBefore(DateTime.utc(day.year, day.month, day.day));

int _unix(Json data, String key) => _required(data, key).toInt();

double _required(Json data, String key) => switch (data[key]) {
  final num value => value.toDouble(),
  _ => throw FormatException('Missing number: $key'),
};

double _optional(Json data, String key, [double fallback = 0]) =>
    switch (data[key]) {
      final num value => value.toDouble(),
      _ => fallback,
    };

Json _object(Json data, String key) => switch (data[key]) {
  final Json value => value,
  _ => throw FormatException('Missing object: $key'),
};

List<Json> _list(Json data, String key) => switch (data[key]) {
  final List<dynamic> value => value.whereType<Json>().toList(),
  _ => const [],
};
