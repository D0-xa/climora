import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/place_clock.dart';

import 'open_weather_api.dart' show Json;

/// Builds a [Forecast] from the One Call response, plus the longer hourly
/// forecast when it is available.
///
/// OpenWeather leaves out anything that isn't happening, such as rain on a dry
/// day, so only the temperature and sky are required. Throws a
/// [FormatException] without those.
Forecast parseForecast({
  required City city,
  required Json oneCall,
  required Json? hourly,
  required DateTime fetchedAt,
}) {
  final current = _object(oneCall, 'current');
  final clock = PlaceClock(
    timezone: oneCall['timezone'] as String? ?? '',
    offset: Duration(seconds: _optional(oneCall, 'timezone_offset').toInt()),
    at: DateTime.fromMillisecondsSinceEpoch(
      _unix(current, 'dt') * 1000,
      isUtc: true,
    ),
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
    for (final time in hoursByTime.keys.toList()..sort()) hoursByTime[time]!,
  ];

  final days = _list(oneCall, 'daily');
  if (days.isEmpty) throw const FormatException('No daily forecast');

  return Forecast(
    city: city,
    clock: clock,
    fetchedAt: fetchedAt,
    current: CurrentWeather(
      temp: _required(current, 'temp'),
      feelsLike: _optional(current, 'feels_like', _required(current, 'temp')),
      sky: parseSky(current),
      conditions: _parseConditions(current, clock),
    ),
    days: [
      for (final (i, day) in days.indexed)
        _parseDay(
          day,
          clock,
          (date) => i == 0 ? hours.take(24).toList() : _hoursOn(date, hours),
        ),
    ],
  );
}

CityWeather parseCityWeather(City city, Json current) => CityWeather(
  city: city,
  temp: _required(_object(current, 'main'), 'temp'),
  sky: parseSky(current),
);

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

double _hourlyPrecipitation(Json hour) =>
    _optional(hour['rain'] as Json? ?? const {}, '1h') +
    _optional(hour['snow'] as Json? ?? const {}, '1h');

String _capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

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
