import 'package:hive_ce/hive.dart';

import 'package:climora/models/city.dart';
import 'package:climora/models/units.dart';

typedef Coordinates = ({double lat, double lon});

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
}
