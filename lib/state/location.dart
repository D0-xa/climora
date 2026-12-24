import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/settings_store.dart';

import 'services.dart';

/// Deliberately has no `==`: every attempt to locate the device notifies
/// listeners, so the same problem is reported again if it happens again.
@immutable
class LocationState {
  const LocationState({this.position, this.isLive = false, this.problem});

  /// Where the device is, or was when last seen. Null if never located.
  final Coordinates? position;

  /// Whether [position] came from the device just now.
  final bool isLive;

  /// What went wrong on the last attempt.
  final LocationProblem? problem;
}

final locationProvider = NotifierProvider<LocationNotifier, LocationState>(
  LocationNotifier.new,
);

class LocationNotifier extends Notifier<LocationState> {
  @override
  LocationState build() =>
      LocationState(position: ref.watch(settingsStoreProvider).lastPosition);

  /// Asks the device where it is, falling back to where it was last seen.
  Future<Coordinates?> locate() async {
    final reading = await ref.read(deviceLocationProvider).read();
    if (!ref.mounted) return null;

    final position = reading.position;
    if (position != null) {
      ref.read(settingsStoreProvider).saveLastPosition(position);
    }
    state = LocationState(
      position: position ?? state.position,
      isLive: position != null,
      problem: reading.problem,
    );
    return state.position;
  }
}
