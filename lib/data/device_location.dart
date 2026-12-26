import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'settings_store.dart' show Coordinates;

/// Why the device could not be located.
enum LocationProblem {
  /// Not allowed yet, and the user wasn't asked this time.
  permissionNeeded,

  /// The user was asked, and refused.
  permissionDenied,

  /// The system won't ask again, so only its settings can allow it.
  permissionBlocked,
  serviceOff,
  unavailable,
}

/// The position may be one that the phone already had, so it says when that was
/// measured.
typedef LocationReading =
    ({Coordinates? position, DateTime? measuredAt, LocationProblem? problem});

/// Wraps the location plugin, so the rest of the app can be tested without it.
///
/// It only reports what happened. Screens decide what to show.
class DeviceLocation {
  const DeviceLocation();

  /// By default Android only accepts a position from the last 5 seconds. It
  /// updates an approximate one every 10 minutes, so that would rarely be in time.
  static final _settings = AndroidSettings(
    accuracy: LocationAccuracy.medium,
    distanceFilter: 100,
    maxUpdateAge: _recent,
    timeLimit: const Duration(seconds: 15),
  );

  /// How old a position the phone already has may be to use it straight away.
  static const _recent = Duration(minutes: 10);

  /// The same, for when a new one can't be had.
  static const _acceptable = Duration(hours: 1);

  /// Only opens system dialogs when [ask] is set, which is for when the user has
  /// just asked to be located.
  Future<LocationReading> read({required bool ask}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (ask && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return _failed(LocationProblem.permissionBlocked);
      }
      if (permission == LocationPermission.denied) {
        return _failed(
          ask
              ? LocationProblem.permissionDenied
              : LocationProblem.permissionNeeded,
        );
      }
      return _found(await _position(ask: ask));
    } on PermissionDeniedException {
      return _failed(LocationProblem.permissionDenied);
    } on LocationServiceDisabledException {
      return _failed(LocationProblem.serviceOff);
    } on Exception catch (e) {
      debugPrint('Could not get the location: $e');
      return _failed(LocationProblem.unavailable);
    }
  }

  /// Android slows down requests for a new position when the user only shares an
  /// approximate one, often past the time limit. So this starts with what the
  /// phone already knows, which is also much faster.
  Future<Position> _position({required bool ask}) async {
    final known = await _lastKnown();
    final age =
        known == null ? null : DateTime.now().difference(known.timestamp);
    if (age != null && age < _recent) return known!;

    // Android offers to turn location on when asked for a new position.
    if (!ask && !await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceDisabledException();
    }

    try {
      return await Geolocator.getCurrentPosition(locationSettings: _settings);
    } on TimeoutException {
      if (age != null && age < _acceptable) return known!;
      rethrow;
    }
  }

  /// Android and Google's location service each remember a position. Google's can
  /// have none for the app, such as just after an approximate location was
  /// allowed, while Android's is minutes old.
  Future<Position?> _lastKnown() async {
    final google = await _remembered(byAndroid: false);
    if (google != null &&
        DateTime.now().difference(google.timestamp) < _recent) {
      return google;
    }
    final android = await _remembered(byAndroid: true);
    if (google == null || android == null) return google ?? android;
    return android.timestamp.isAfter(google.timestamp) ? android : google;
  }

  Future<Position?> _remembered({required bool byAndroid}) async {
    try {
      return await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: byAndroid,
      );
    } on PermissionDeniedException {
      rethrow;
    } on Exception catch (e) {
      debugPrint('No last known position: $e');
      return null;
    }
  }

  /// Where the phone is while the app is closed, without ever asking for anything.
  ///
  /// What the phone already knows costs no battery. Other apps usually keep that
  /// recent.
  Future<LocationReading> readInBackground() async {
    const recent = Duration(hours: 2);
    try {
      if (!await isAlwaysAllowed()) {
        return _failed(LocationProblem.permissionNeeded);
      }
      final known = await _lastKnown();
      if (known != null &&
          DateTime.now().difference(known.timestamp) < recent) {
        return _found(known);
      }
      try {
        return _found(
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: Duration(seconds: 15),
            ),
          ),
        );
      } on Exception {
        if (known == null) rethrow;
        return _found(known);
      }
    } on Exception catch (e) {
      debugPrint('Could not get the location: ${e.runtimeType}');
      return _failed(LocationProblem.unavailable);
    }
  }

  /// Whether the app may know where the phone is while it is closed.
  Future<bool> isAlwaysAllowed() async =>
      await Geolocator.checkPermission() == LocationPermission.always;

  /// What the phone calls the option that allows this. It is in the phone's
  /// language, which can differ from the app's. Null before Android 11.
  Future<String?> alwaysOption() async {
    try {
      final name = await const MethodChannel(
        'climora/location',
      ).invokeMethod<String>('alwaysOption');
      return name == null || name.isEmpty ? null : name;
    } on Exception catch (e) {
      debugPrint('No name for the option: ${e.runtimeType}');
      return null;
    }
  }

  /// Android wants the ordinary permission first. For this one it opens a page of
  /// its settings, but ignores the request from people who only share an
  /// approximate location. They have to go there by themselves.
  Future<bool> askAlways() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always;
    } on Exception catch (e) {
      debugPrint('Could not ask for the location: ${e.runtimeType}');
      return false;
    }
  }

  static LocationReading _found(Position p) => (
    position: (lat: p.latitude, lon: p.longitude),
    measuredAt: p.timestamp,
    problem: null,
  );

  static LocationReading _failed(LocationProblem problem) => (
    position: null,
    measuredAt: null,
    problem: problem,
  );

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
