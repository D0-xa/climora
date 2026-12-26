import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:climora/models/city.dart';

/// The user can turn each of these off in the phone's settings.
enum NotificationChannel {
  alerts(
    'Weather alerts',
    'Warnings from national weather agencies',
    Importance.high,
  ),
  rain(
    'Rain and snow',
    'When it starts within the hour',
    Importance.defaultImportance,
  );

  const NotificationChannel(this.label, this.description, this.importance);

  final String label;
  final String description;
  final Importance importance;
}

/// What a notification is about, and so what tapping it opens.
@immutable
class NotificationTarget {
  const NotificationTarget({
    required this.channel,
    required this.place,
    required this.picked,
  });

  final NotificationChannel channel;
  final City place;

  /// Whether the user picked [place], rather than being there.
  final bool picked;

  String toPayload() => jsonEncode({
    'channel': channel.name,
    'place': place.toMap(),
    'picked': picked,
  });

  static NotificationTarget? fromPayload(String? payload) {
    try {
      final json = jsonDecode(payload!) as Map;
      return NotificationTarget(
        channel: NotificationChannel.values.byName(json['channel'] as String),
        place: City.fromMap(json['place'] as Map),
        picked: json['picked'] as bool,
      );
    } on Object {
      // From another version of the app.
      return null;
    }
  }
}

/// Wraps the notification plugin, so the rest of the app can be tested without
/// it.
class Notifications {
  Notifications();

  static const _setup = InitializationSettings(
    android: AndroidInitializationSettings('ic_notification'),
  );

  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  /// Calls [onTap] for each notification that is tapped from now on, and for the
  /// one that opened the app, if any.
  Future<void> listen(void Function(NotificationTarget) onTap) async {
    void open(NotificationResponse? response) {
      final target = NotificationTarget.fromPayload(response?.payload);
      if (target != null) onTap(target);
    }

    await _plugin.initialize(
      settings: _setup,
      onDidReceiveNotificationResponse: open,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      open(launch!.notificationResponse);
    }
  }

  Future<bool> areAllowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  /// Lets the system ask, unless the user has refused too often.
  Future<bool> ask() async =>
      await _android?.requestNotificationsPermission() ?? false;

  /// Replaces any notification with the same [id]. It goes away by itself after
  /// [lifetime], when it is no longer true.
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationTarget target,
    required Duration lifetime,
  }) async {
    await _plugin.initialize(settings: _setup);
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: target.toPayload(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          target.channel.name,
          target.channel.label,
          channelDescription: target.channel.description,
          importance: target.channel.importance,
          styleInformation: BigTextStyleInformation(body),
          timeoutAfter: lifetime.inMilliseconds,
        ),
      ),
    );
  }
}
