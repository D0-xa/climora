import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'settings_store.dart' show Coordinates;

/// Why the device could not be located.
enum LocationProblem { permissionDenied, serviceOff, unavailable }

typedef LocationReading = ({Coordinates? position, LocationProblem? problem});

/// Wraps the location plugin, so the rest of the app can be tested without it.
///
/// It only reports what happened. Screens decide what to show.
class DeviceLocation {
  const DeviceLocation();

  static const _settings = LocationSettings(
    accuracy: LocationAccuracy.medium,
    distanceFilter: 100,
    timeLimit: Duration(seconds: 15),
  );

  /// How old a position the phone already has may be to use it straight away.
  static const _recent = Duration(minutes: 10);

  /// The same, for when a new one can't be had.
  static const _acceptable = Duration(hours: 1);

  Future<LocationReading> read() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _found(await _position());
    } on PermissionDeniedException {
      return (position: null, problem: LocationProblem.permissionDenied);
    } on LocationServiceDisabledException {
      return (position: null, problem: LocationProblem.serviceOff);
    } on Exception catch (e) {
      debugPrint('Could not get the location: $e');
      return (position: null, problem: LocationProblem.unavailable);
    }
  }

  /// Android slows down requests for a new position when the user only shares an
  /// approximate one, often past the time limit. So this starts with what the
  /// phone already knows, which is also much faster.
  Future<Position> _position() async {
    final known = await _lastKnown();
    final age =
        known == null ? null : DateTime.now().difference(known.timestamp);
    if (age != null && age < _recent) return known!;

    try {
      return await Geolocator.getCurrentPosition(locationSettings: _settings);
    } on TimeoutException {
      if (age != null && age < _acceptable) return known!;
      rethrow;
    }
  }

  Future<Position?> _lastKnown() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } on PermissionDeniedException {
      rethrow;
    } on Exception catch (e) {
      debugPrint('No last known position: $e');
      return null;
    }
  }

  static LocationReading _found(Position p) => (
    position: (lat: p.latitude, lon: p.longitude),
    problem: null,
  );

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
