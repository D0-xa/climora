import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum PrecipitationKind { rain, snow, both }

/// Rain or snow in the coming minutes. Only exists when there is some.
@immutable
class NextHour {
  const NextHour._({
    required this.minutes,
    required this.kind,
    required this.startsIn,
    required this.stopsIn,
    required this.returnsIn,
    required this.peak,
  });

  /// Looks through [minutes], one amount for each minute from now on. Returns null
  /// when it stays dry, or when too few are left to say much.
  static NextHour? of(List<double> minutes, PrecipitationKind kind) {
    if (minutes.length < _fewest) return null;

    final start = minutes.indexWhere(_isWet);
    if (start < 0) return null;
    final stop = _dryFrom(minutes, start);
    final back = stop == null ? -1 : minutes.indexWhere(_isWet, stop);

    return NextHour._(
      minutes: minutes,
      kind: kind,
      startsIn: start,
      stopsIn: stop,
      returnsIn: back < 0 ? null : back,
      peak: minutes.sublist(start, stop).reduce(math.max),
    );
  }

  static const _fewest = 10;

  /// When it should all be over, also what comes back, or how far the minutes
  /// reach. They count from [now].
  DateTime endAfter(DateTime now) =>
      now.add(Duration(minutes: minutes.lastIndexWhere(_isWet) + 1));

  /// What comes back after [stopsIn], if anything does.
  NextHour? get afterBreak {
    final stop = stopsIn;
    if (stop == null || returnsIn == null) return null;
    return of([
      for (final (i, amount) in minutes.indexed) i < stop ? 0 : amount,
    ], kind);
  }

  /// A shorter pause isn't worth calling the end of the rain.
  static const _shortestBreak = 5;

  /// Rain or snow in each minute, in mm per hour.
  final List<double> minutes;
  final PrecipitationKind kind;

  /// Minutes until it starts, or 0 if it already has.
  final int startsIn;

  /// Minutes until it stops, or null if it doesn't within [minutes].
  final int? stopsIn;

  /// Minutes until it is back after [stopsIn], or null if it stays dry.
  final int? returnsIn;

  /// The heaviest it gets before [stopsIn], in mm per hour.
  final double peak;

  /// OpenWeather's own lowest amounts are just above this.
  static bool _isWet(double amount) => amount >= 0.1;

  /// Where the first real break after [start] begins, if there is one.
  static int? _dryFrom(List<double> minutes, int start) {
    var from = minutes.indexWhere((amount) => !_isWet(amount), start);
    while (from >= 0) {
      final next = minutes.indexWhere(_isWet, from);
      // Dry until the end counts, however few minutes that is.
      if (next < 0 || next - from >= _shortestBreak) return from;
      from = minutes.indexWhere((amount) => !_isWet(amount), next);
    }
    return null;
  }
}
