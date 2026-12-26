import 'package:flutter/foundation.dart';

/// A place the user can see the weather for.
@immutable
class City {
  const City({
    required this.name,
    required this.lat,
    required this.lon,
    this.state,
    this.country,
    this.names,
  });

  /// A place that OpenWeather has no name for.
  const City.unnamed({required this.lat, required this.lon})
    : name = _unnamed,
      state = null,
      country = null,
      names = const {};

  factory City.fromMap(Map<dynamic, dynamic> map) => City(
    name: map['name'] as String,
    lat: (map['lat'] as num).toDouble(),
    lon: (map['lon'] as num).toDouble(),
    state: map['state'] as String?,
    country: map['country'] as String?,
    names: (map['names'] as Map?)?.cast(),
  );

  /// Also what older versions saved.
  static const _unnamed = 'Current location';

  /// OpenWeather's usual name, mostly the English one. `AppText.city` has the one
  /// to show.
  final String name;
  final double lat;
  final double lon;
  final String? state;

  /// ISO 3166 country code, such as `GB`.
  final String? country;

  /// The names in the app's other languages, by language code. Null if they were
  /// never looked up, as for a city saved by an older version.
  final Map<String, String>? names;

  bool get isUnnamed => name == _unnamed;

  City copyWith({double? lat, double? lon, Map<String, String>? names}) => City(
    name: name,
    lat: lat ?? this.lat,
    lon: lon ?? this.lon,
    state: state,
    country: country,
    names: names ?? this.names,
  );

  /// The state and country, for telling apart places that share a name.
  String get region => [if (state != name) state, country].nonNulls.join(', ');

  /// Whether both are the same place, even if the coordinates differ slightly.
  ///
  /// OpenWeather lists some places more than once a few hundred metres apart,
  /// and the device's own position moves around within a city.
  bool isSamePlace(City other) =>
      name == other.name &&
      state == other.state &&
      country == other.country &&
      isNear(other.lat, other.lon, degrees: 0.1);

  /// The default is about 3 km. An approximate location is only accurate to
  /// about 2 km, so it can jump that far without the device moving.
  bool isNear(double otherLat, double otherLon, {double degrees = 0.03}) =>
      (lat - otherLat).abs() < degrees && (lon - otherLon).abs() < degrees;

  Map<String, Object?> toMap() => {
    'name': name,
    'lat': lat,
    'lon': lon,
    'state': state,
    'country': country,
    'names': names,
  };

  /// Without the [names], which can be added later.
  @override
  bool operator ==(Object other) =>
      other is City &&
      name == other.name &&
      lat == other.lat &&
      lon == other.lon &&
      state == other.state &&
      country == other.country;

  @override
  int get hashCode => Object.hash(name, lat, lon, state, country);
}
