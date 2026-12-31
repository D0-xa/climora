import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:climora/models/watch.dart';

import 'services.dart';
import 'settings.dart';

final notificationChoicesProvider =
    NotifierProvider<NotificationChoicesNotifier, NotificationChoices>(
      NotificationChoicesNotifier.new,
    );

class NotificationChoicesNotifier extends Notifier<NotificationChoices> {
  @override
  NotificationChoices build() {
    // The language and the clock are the background check's too.
    ref.listen(formatProvider, (_, _) => sync());
    return ref.watch(settingsStoreProvider).notifications;
  }

  bool get _isOn => state.alerts || state.rain;

  Future<void> set(NotificationChoices choices) async {
    state = choices;
    unawaited(ref.read(settingsStoreProvider).saveNotifications(choices));
    if (_isOn) {
      await sync();
    } else {
      await _quietly(() => ref.read(scheduleChecksProvider)(on: false));
    }
  }

  /// Tells the background check what to look for and what the user has already
  /// seen. Call it when either changes.
  Future<void> sync() async {
    if (!_isOn) return;
    final saved = ref.read(weatherRepositoryProvider).saved();
    final stored = ref.read(settingsStoreProvider).forecast;
    final now = ref.read(nowProvider)();
    final forecast = saved.forecast;
    final format = ref.read(formatProvider);
    // Without weather, long ago, so that the check doesn't wait for its turn.
    final fetchedAt =
        stored?.fetchedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final watch = Watch(
      choices: state,
      twentyFourHour: format.twentyFourHour,
      language: format.texts.localeName,
      savedAt: fetchedAt,
      place: stored?.city,
      picked: saved.picked != null,
      seen: [
        for (final alert
            in forecast?.alertsAt(forecast.clock.local(now)) ?? const [])
          alert.id,
      ],
      wetUntil: forecast?.nextHourAt(Duration.zero)?.endAfter(fetchedAt),
    );
    await _quietly(() async {
      await ref.read(watchFilesProvider).saveWatch(watch);
      // Also after an update of the app, which can move where Android starts.
      await ref.read(scheduleChecksProvider)(on: true);
    });
  }

  /// The weather on screen matters more than this.
  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (e) {
      debugPrint('Could not set up the background check: ${e.runtimeType}');
    }
  }
}

/// What the phone's settings allow. They can change while the app is away, so
/// invalidate this when it comes back.
final notificationAccessProvider = FutureProvider.autoDispose((ref) async {
  final notifications = await ref.watch(notificationsProvider).areAllowed();
  final follow = await ref.watch(deviceLocationProvider).isAlwaysAllowed();
  return (notifications: notifications, follow: follow);
});
