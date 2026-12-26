import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:climora/data/device_location.dart';

/// Answers like the phone does. Only the position requests are counted.
class _FakeGeolocator extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.whileInUse;

  /// What the user answers when asked, if they are.
  LocationPermission answer = LocationPermission.denied;
  int prompts = 0;
  bool serviceOn = true;
  Position? known;
  Object? knownError;

  /// What Android itself remembers, apart from Google's location service.
  Position? knownByAndroid;

  /// Null when a new position takes too long.
  Position? current;
  int requests = 0;
  LocationSettings? settings;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    prompts++;
    return permission = answer;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    if (permission == LocationPermission.denied) {
      throw const PermissionDeniedException('denied');
    }
    if (forceLocationManager) return knownByAndroid;
    if (knownError case final error?) throw error;
    return known;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    requests++;
    settings = locationSettings;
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

  Future<LocationReading> read({bool ask = false}) =>
      const DeviceLocation().read(ask: ask);
  Matcher at(double lat, {int minutesAgo = 0}) => isA<LocationReading>()
      .having((r) => r.position, 'position', (lat: lat, lon: 3))
      .having((r) => r.problem, 'problem', isNull)
      .having(
        (r) => DateTime.now().difference(r.measuredAt!).inMinutes,
        'age',
        minutesAgo,
      );
  const nowhere = (
    position: null,
    measuredAt: null,
    problem: LocationProblem.unavailable,
  );

  test('uses a recent position without asking for a new one', () async {
    phone
      ..known = _position(6, age: const Duration(minutes: 9))
      ..current = _position(7);
    expect(await read(), at(6, minutesAgo: 9));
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
    expect(await read(), at(6, minutesAgo: 50));

    phone.known = _position(6, age: const Duration(hours: 2));
    expect(await read(), nowhere);

    phone.known = null;
    expect(await read(), nowhere);
  });

  test('uses what Android remembers when Google has nothing better', () async {
    phone.knownByAndroid = _position(8, age: const Duration(minutes: 6));
    expect(await read(ask: true), at(8, minutesAgo: 6));

    phone.known = _position(6, age: const Duration(hours: 3));
    expect(await read(ask: true), at(8, minutesAgo: 6));
    expect(phone.requests, 0);

    // The newest wins, whoever has it.
    phone
      ..known = _position(6, age: const Duration(minutes: 20))
      ..knownByAndroid = _position(8, age: const Duration(minutes: 40));
    expect(await read(), at(6, minutesAgo: 20));
  });

  test('accepts a position that is minutes old as a new one', () async {
    phone.current = _position(7);
    await read();
    expect(
      phone.settings!.toJson()['maxUpdateAge'],
      const Duration(minutes: 10).inMilliseconds,
    );
  });

  test('a problem with the last position does not stop a new one', () async {
    phone
      ..knownError = const PositionUpdateException('broken')
      ..current = _position(7);
    expect(await read(), at(7));
  });

  group('permission', () {
    setUp(() {
      phone
        ..permission = LocationPermission.denied
        ..current = _position(7);
    });

    test('is only asked for when the user wants to be located', () async {
      expect((await read()).problem, LocationProblem.permissionNeeded);
      expect(phone.prompts, 0);

      phone.answer = LocationPermission.whileInUse;
      expect(await read(ask: true), at(7));
      expect(phone.prompts, 1);
      expect(await read(), at(7));
    });

    test('a refusal is told apart from never being asked again', () async {
      final asked = await read(ask: true);
      expect(asked.problem, LocationProblem.permissionDenied);

      phone.answer = LocationPermission.deniedForever;
      final blocked = await read(ask: true);
      expect(blocked.problem, LocationProblem.permissionBlocked);
    });
  });

  test('Android only offers to turn location on when asked', () async {
    phone
      ..serviceOn = false
      ..current = _position(7);
    expect((await read()).problem, LocationProblem.serviceOff);
    expect(phone.requests, 0);

    await read(ask: true);
    expect(phone.requests, 1);
  });
}
