import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:climora/data/device_location.dart';

/// Answers like the phone does. Only the position requests are counted.
class _FakeGeolocator extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.whileInUse;
  Position? known;
  Object? knownError;

  /// Null when a new position takes too long.
  Position? current;
  int requests = 0;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    if (permission == LocationPermission.denied) {
      throw const PermissionDeniedException('denied');
    }
    if (knownError case final error?) throw error;
    return known;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    requests++;
    return current ?? (throw TimeoutException('too slow'));
  }
}

Position _position(double lat, {Duration age = Duration.zero}) => Position(
  latitude: lat,
  longitude: 3,
  timestamp: DateTime.now().subtract(age),
  accuracy: 2000,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late _FakeGeolocator phone;
  final original = GeolocatorPlatform.instance;

  setUp(() => GeolocatorPlatform.instance = phone = _FakeGeolocator());
  tearDown(() => GeolocatorPlatform.instance = original);

  Future<LocationReading> read() => const DeviceLocation().read();
  LocationReading at(double lat) => (
    position: (lat: lat, lon: 3),
    problem: null,
  );
  const nowhere = (position: null, problem: LocationProblem.unavailable);

  test('uses a recent position without asking for a new one', () async {
    phone
      ..known = _position(6, age: const Duration(minutes: 9))
      ..current = _position(7);
    expect(await read(), at(6));
    expect(phone.requests, 0);
  });

  test('asks for a new one when the last is old or missing', () async {
    phone
      ..known = _position(6, age: const Duration(minutes: 11))
      ..current = _position(7);
    expect(await read(), at(7));

    phone.known = null;
    expect(await read(), at(7));
  });

  test('falls back to one from the last hour when that is too slow', () async {
    phone.known = _position(6, age: const Duration(minutes: 50));
    expect(await read(), at(6));

    phone.known = _position(6, age: const Duration(hours: 2));
    expect(await read(), nowhere);

    phone.known = null;
    expect(await read(), nowhere);
  });

  test('a problem with the last position does not stop a new one', () async {
    phone
      ..knownError = const PositionUpdateException('broken')
      ..current = _position(7);
    expect(await read(), at(7));
  });

  test('a refused permission is reported as one', () async {
    phone.permission = LocationPermission.denied;
    expect(await read(), (
      position: null,
      problem: LocationProblem.permissionDenied,
    ));
  });
}
