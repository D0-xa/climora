import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/settings_store.dart';

import 'services.dart';

/// Deliberately has no `==`: every attempt to locate the device notifies
/// listeners, so the same problem is reported again if it happens again.
@immutable
class LocationState {
  const LocationState({
    this.position,
    this.isLive = false,
    this.measuredAt,
    this.problem,
    this.asked = false,
  });

  /// Where the device is, or was when last seen. Null if never located.
  final Coordinates? position;

  /// Whether the last attempt found the device.
  final bool isLive;

  /// When the device measured [position], if it did since the app started.
  final DateTime? measuredAt;

  /// What went wrong on the last attempt.
  final LocationProblem? problem;

  /// Whether the user asked for the last attempt, and so expects an answer.
  final bool asked;
}

final locationProvider = NotifierProvider<LocationNotifier, LocationState>(
  LocationNotifier.new,
);

class LocationNotifier extends Notifier<LocationState> {
  @override
  LocationState build() =>
      LocationState(position: ref.watch(settingsStoreProvider).lastPosition);

  /// Asks the device where it is, falling back to where it was last seen.
  ///
  /// Only set [ask] when the user has just asked to be located. It allows the
  /// system to show its permission dialog.
  Future<Coordinates?> locate({bool ask = false}) async {
    final reading = await ref.read(deviceLocationProvider).read(ask: ask);
    if (!ref.mounted) return null;

    final position = reading.position;
    if (position != null) {
      ref.read(settingsStoreProvider).saveLastPosition(position);
    }
    state = LocationState(
      position: position ?? state.position,
      isLive: position != null,
      measuredAt: reading.measuredAt ?? state.measuredAt,
      problem: reading.problem,
      asked: ask,
    );
    return state.position;
  }
}

/// Whether the device is still where it was found, as far as we know. After 10
/// minutes it may have moved, with or without a connection.
final isLocationCurrentProvider = Provider.autoDispose<bool>((ref) {
  final LocationState(:isLive, :measuredAt) = ref.watch(locationProvider);
  if (!isLive || measuredAt == null) return false;

  final age = ref.watch(nowProvider)().difference(measuredAt);
  final left = const Duration(minutes: 10) - age;
  if (left <= Duration.zero) return false;
  final expiry = Timer(left, ref.invalidateSelf);
  ref.onDispose(expiry.cancel);
  return true;
});
