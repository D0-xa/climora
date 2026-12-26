import 'package:hive_ce/hive.dart';

import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/units.dart';
import 'package:climora/models/watch.dart';

typedef Coordinates = ({double lat, double lon});

/// A forecast as OpenWeather sent it, to be parsed again.
typedef SavedForecast =
    ({
      City city,

      /// Whether the user picked [city], rather than being there.
      bool picked,

      /// JSON text. Hive would return maps of another type than the parser reads.
      String oneCall,
      String? hourly,
      String? air,
      DateTime fetchedAt,
    });

/// What the app remembers between launches.
class SettingsStore {
  const SettingsStore(this._box);

  static const boxName = 'climora';

  final Box<dynamic> _box;

  Units get units => switch (_box.get('units')) {
    // Before 1.2.0 there was one choice for everything, saved as a word.
    'imperial' => Units.imperial,
    final Map saved => Units(
      temperature: _named(TemperatureUnit.values, saved['temperature']),
      wind: _named(WindUnit.values, saved['wind']),
      pressure: _named(PressureUnit.values, saved['pressure']),
      precipitation: _named(PrecipitationUnit.values, saved['precipitation']),
    ),
    _ => Units.metric,
  };

  Future<void> saveUnits(Units units) => _box.put('units', {
    'temperature': units.temperature.name,
    'wind': units.wind.name,
    'pressure': units.pressure.name,
    'precipitation': units.precipitation.name,
  });

  ClockChoice get clock => _named(ClockChoice.values, _box.get('clock'));

  Future<void> saveClock(ClockChoice clock) => _box.put('clock', clock.name);

  AppLanguage get language =>
      _named(AppLanguage.values, _box.get('language'));

  Future<void> saveLanguage(AppLanguage language) =>
      _box.put('language', language.name);

  /// All off until the user turns them on.
  NotificationChoices get notifications => switch (_box.get('notifications')) {
    {
      'alerts': final bool alerts,
      'rain': final bool rain,
      'follow': final bool follow,
    } =>
      (alerts: alerts, rain: rain, follow: follow),
    _ => (alerts: false, rain: false, follow: false),
  };

  Future<void> saveNotifications(NotificationChoices choices) =>
      _box.put('notifications', {
        'alerts': choices.alerts,
        'rain': choices.rain,
        'follow': choices.follow,
      });

  /// The first value is the default, also for a name from another version.
  static T _named<T extends Enum>(List<T> values, Object? name) =>
      values.firstWhere((value) => value.name == name, orElse: () => values[0]);

  List<City> get cities => [
    for (final map in _box.get('cities', defaultValue: const []) as List)
      City.fromMap(map as Map),
  ];

  Future<void> saveCities(List<City> cities) =>
      _box.put('cities', [for (final city in cities) city.toMap()]);

  /// Where the device was last seen, for when it can't be located now.
  Coordinates? get lastPosition => switch (_box.get('lastPosition')) {
    {'lat': final double lat, 'lon': final double lon} => (lat: lat, lon: lon),
    _ => null,
  };

  Future<void> saveLastPosition(Coordinates position) =>
      _box.put('lastPosition', {'lat': position.lat, 'lon': position.lon});

  /// The weather to open with next time.
  SavedForecast? get forecast => switch (_box.get('forecast')) {
    {
          'city':
              {'name': String _, 'lat': num _, 'lon': num _} && final Map city,
          'picked': final bool picked,
          'oneCall': final String oneCall,
          'hourly': final String? hourly,
          'fetchedAt': final int fetchedAt,
        } &&
        final Map saved =>
      (
        city: City.fromMap(city),
        picked: picked,
        oneCall: oneCall,
        hourly: hourly,
        // Missing from a forecast saved by an older version.
        air: saved['air'] as String?,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(fetchedAt),
      ),
    _ => null,
  };

  Future<void> saveForecast(SavedForecast forecast) => _box.put('forecast', {
    'city': forecast.city.toMap(),
    'picked': forecast.picked,
    'oneCall': forecast.oneCall,
    'hourly': forecast.hourly,
    'air': forecast.air,
    'fetchedAt': forecast.fetchedAt.millisecondsSinceEpoch,
  });
}
