import 'package:sugar/sugar.dart';

/// Converts moments in time to the wall-clock time at a forecast's location.
///
/// Results are flagged as UTC but hold local time. That keeps Dart from
/// shifting them to the phone's own timezone when they are formatted.
class PlaceClock {
  /// [offset] is what OpenWeather reports for [at]. The named timezone is only
  /// trusted when it agrees, because its rules ship with the app and can be out
  /// of date. Otherwise the offset is used, which ignores a daylight saving
  /// change later in the forecast.
  factory PlaceClock({
    required String timezone,
    required Duration offset,
    required DateTime at,
  }) {
    final zone = Timezone(timezone);
    final agrees = _inZone(zone, at) == at.toUtc().add(offset);
    return PlaceClock._(agrees ? zone : null, offset);
  }

  const PlaceClock.fixed(this._offset) : _zone = null;

  const PlaceClock._(this._zone, this._offset);

  final Timezone? _zone;
  final Duration _offset;

  DateTime local(DateTime moment) {
    final zone = _zone;
    return zone == null ? moment.toUtc().add(_offset) : _inZone(zone, moment);
  }

  DateTime fromUnix(int seconds) =>
      local(DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true));

  static DateTime _inZone(Timezone zone, DateTime moment) {
    final t = ZonedDateTime.fromEpochMilliseconds(
      zone,
      moment.millisecondsSinceEpoch,
    );
    return DateTime.utc(
      t.year,
      t.month,
      t.day,
      t.hour,
      t.minute,
      t.second,
      t.millisecond,
    );
  }
}
