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

  Future<LocationReading> read() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: _settings,
      );
      return (position: (lat: p.latitude, lon: p.longitude), problem: null);
    } on PermissionDeniedException {
      return (position: null, problem: LocationProblem.permissionDenied);
    } on LocationServiceDisabledException {
      return (position: null, problem: LocationProblem.serviceOff);
    } on Exception catch (e) {
      debugPrint('Could not get the location: $e');
      return (position: null, problem: LocationProblem.unavailable);
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
