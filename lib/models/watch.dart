import 'package:flutter/foundation.dart';

import 'city.dart';

/// What the user wants to be notified about.
typedef NotificationChoices =
    ({
      bool alerts,
      bool rain,

      /// Whether to check where the phone is now, rather than where the app last
      /// saw it.
      bool follow,
    });

/// What the app tells the background check, which can't read the app's own
/// storage while the app may be using it.
@immutable
class Watch {
  const Watch({
    required this.choices,
    required this.twentyFourHour,
    required this.language,
    required this.savedAt,
    this.place,
    this.picked = false,
    this.seen = const [],
    this.wetUntil,
  });

  factory Watch.fromJson(Map<String, dynamic> json) => Watch(
    choices: (
      alerts: json['alerts'] as bool,
      rain: json['rain'] as bool,
      follow: json['follow'] as bool,
    ),
    twentyFourHour: json['twentyFourHour'] as bool,
    // Missing from one that an older version saved.
    language: json['language'] as String? ?? 'en',
    savedAt: _time(json['savedAt'])!,
    place: _city(json['place']),
    picked: json['picked'] as bool,
    seen: (json['seen'] as List).cast(),
    wetUntil: _time(json['wetUntil']),
  );

  final NotificationChoices choices;
  final bool twentyFourHour;

  /// The code of the language that the app is in.
  final String language;

  /// When the weather at [place] was fetched.
  final DateTime savedAt;

  /// The place the app opens with. Null before there is one.
  final City? place;

  /// Whether the user picked [place], rather than being there.
  final bool picked;

  /// The alerts that the app has shown, by [WeatherAlert.id].
  final List<String> seen;

  /// When the rain or snow that the app has shown should be over.
  final DateTime? wetUntil;

  Map<String, Object?> toJson() => {
    'alerts': choices.alerts,
    'rain': choices.rain,
    'follow': choices.follow,
    'twentyFourHour': twentyFourHour,
    'language': language,
    'savedAt': savedAt.millisecondsSinceEpoch,
    'place': place?.toMap(),
    'picked': picked,
    'seen': seen,
    'wetUntil': wetUntil?.millisecondsSinceEpoch,
  };
}

/// What the background check remembers for the next one. The app never writes it.
@immutable
class WatchMemory {
  const WatchMemory({
    this.place,
    this.checkedAt,
    this.hasMinutes = true,
    this.alerts = const [],
    this.wetUntil,
  });

  factory WatchMemory.fromJson(Map<String, dynamic> json) => WatchMemory(
    place: _city(json['place']),
    checkedAt: _time(json['checkedAt']),
    hasMinutes: json['hasMinutes'] as bool,
    alerts: (json['alerts'] as List).cast(),
    wetUntil: _time(json['wetUntil']),
  );

  /// Where the rest is about.
  final City? place;

  /// When the full forecast was last fetched.
  final DateTime? checkedAt;

  /// Whether [place] has a forecast for every minute.
  final bool hasMinutes;

  /// The alerts at the last check, by [WeatherAlert.id].
  final List<String> alerts;

  /// When the rain or snow that was last announced should be over.
  final DateTime? wetUntil;

  Map<String, Object?> toJson() => {
    'place': place?.toMap(),
    'checkedAt': checkedAt?.millisecondsSinceEpoch,
    'hasMinutes': hasMinutes,
    'alerts': alerts,
    'wetUntil': wetUntil?.millisecondsSinceEpoch,
  };
}

DateTime? _time(Object? milliseconds) =>
    milliseconds is int
        ? DateTime.fromMillisecondsSinceEpoch(milliseconds)
        : null;

City? _city(Object? map) => map is Map ? City.fromMap(map) : null;
