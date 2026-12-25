import 'package:hive_ce/hive.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/units.dart';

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
      DateTime fetchedAt,
    });

/// What the app remembers between launches.
class SettingsStore {
  const SettingsStore(this._box);

  static const boxName = 'climora';

  final Box<dynamic> _box;

  UnitSystem get units =>
      _box.get('units') == UnitSystem.imperial.name
          ? UnitSystem.imperial
          : UnitSystem.metric;

  Future<void> saveUnits(UnitSystem units) => _box.put('units', units.name);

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
      'city': {'name': String _, 'lat': num _, 'lon': num _} && final Map city,
      'picked': final bool picked,
      'oneCall': final String oneCall,
      'hourly': final String? hourly,
      'fetchedAt': final int fetchedAt,
    } =>
      (
        city: City.fromMap(city),
        picked: picked,
        oneCall: oneCall,
        hourly: hourly,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(fetchedAt),
      ),
    _ => null,
  };

  Future<void> saveForecast(SavedForecast forecast) => _box.put('forecast', {
    'city': forecast.city.toMap(),
    'picked': forecast.picked,
    'oneCall': forecast.oneCall,
    'hourly': forecast.hourly,
    'fetchedAt': forecast.fetchedAt.millisecondsSinceEpoch,
  });
}
