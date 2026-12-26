import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/watch.dart';
import 'package:climora/state/notifications.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';

import 'settings_group.dart';

/// Turns notifications on and off, and asks for what they need.
///
/// A switch is only on if the phone's settings allow it too, so it never
/// promises something that can't arrive.
class NotificationSettings extends ConsumerStatefulWidget {
  const NotificationSettings({super.key});

  @override
  ConsumerState<NotificationSettings> createState() =>
      _NotificationSettingsState();
}

class _NotificationSettingsState extends ConsumerState<NotificationSettings> {
  late final AppLifecycleListener _lifecycle;

  /// What the user went to the phone's settings for, to turn on once it is
  /// allowed there.
  ({NotificationChoices choices, Future<bool> Function() isAllowed})? _waiting;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onReturn);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onReturn() async {
    ref.invalidate(notificationAccessProvider);
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && await waiting.isAllowed() && mounted) {
      await ref.read(notificationChoicesProvider.notifier).set(waiting.choices);
    }
  }

  /// Changes the choices once allowed, and otherwise offers the phone's
  /// settings.
  Future<void> _turnOn(
    NotificationChoices choices, {
    required Future<bool> Function() ask,
    required Future<bool> Function() isAllowed,
    required String title,
    required String explanation,
  }) async {
    final allowed = await ask();
    if (!mounted) return;
    ref.invalidate(notificationAccessProvider);
    if (allowed) {
      await ref.read(notificationChoicesProvider.notifier).set(choices);
    } else {
      await _explain(
        title,
        explanation,
        onOpen: () => _waiting = (choices: choices, isAllowed: isAllowed),
      );
    }
  }

  Future<void> _setNotifications(NotificationChoices choices, bool on) =>
      on
          ? _turnOn(
            choices,
            ask: ref.read(notificationsProvider).ask,
          isAllowed: ref.read(notificationsProvider).areAllowed,
            title: 'Allow notifications in settings',
            explanation:
                'To be notified, open the app settings and allow notifications '
                'from Climora.',
          )
          : ref.read(notificationChoicesProvider.notifier).set(choices);

  Future<void> _setFollow(NotificationChoices choices, bool on) async {
    final location = ref.read(deviceLocationProvider);
    if (!on) {
      return ref.read(notificationChoicesProvider.notifier).set(choices);
    }
    if (!await location.isAlwaysAllowed()) {
      if (!mounted) return;
      final goOn = await _dialog(
        'Follow your location?',
        'Climora then also reads your location while the app is closed or not in '
            'use, so that notifications are about where you are.\n\n'
            'It only uses it to get the weather there. Android asks you to '
            'choose "Allow all the time".',
        action: 'Continue',
      );
      if (!goOn || !mounted) return;
    }
    await _turnOn(
      choices,
      ask: location.askAlways,
      isAllowed: location.isAlwaysAllowed,
      title: 'Allow location all the time',
      explanation:
          'Open the app settings, then Permissions and Location, and choose '
          '"Allow all the time".',
    );
  }

  Future<void> _explain(
    String title,
    String text, {
    VoidCallback? onOpen,
  }) async {
    if (await _dialog(title, text, action: 'Open settings')) {
      onOpen?.call();
      await ref.read(deviceLocationProvider).openAppSettings();
    }
  }

  Future<bool> _dialog(
    String title,
    String text, {
    required String action,
  }) async =>
      await showAdaptiveDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog.adaptive(
              scrollable: true,
              title: Text(title),
              content: Text(text),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Not now'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final choices = ref.watch(notificationChoicesProvider);
    final access = ref.watch(notificationAccessProvider).value;
    final format = ref.watch(formatProvider);
    String clock(int hour) => format.time(DateTime.utc(2000, 1, 1, hour));

    final allowed = access?.notifications ?? false;
    final alerts = choices.alerts && allowed;
    final rain = choices.rain && allowed;

    return SettingsGroup(
      title: 'Notifications',
      trailing: IconButton(
        icon: Icon(Icons.info_outline, color: context.colors.dialogIcon),
        tooltip: 'Late or missing notifications',
        onPressed:
            () => _explain(
              'Late or missing notifications',
              'Climora checks the weather about every 30 minutes. To save '
                  'battery, phones can delay this, or stop it for apps you '
                  "haven't opened in a while.\n\n"
                  'If notifications come late, look in the app settings for '
                  'battery, and turn off battery saving for Climora. Every phone '
                  'calls this something different.\n\n'
                  'Never rely on these notifications in an emergency. Follow '
                  'local advice too.',
            ),
      ),
      children: [
        SettingsSwitch(
          icon: Icons.warning_amber,
          title: 'Weather alerts',
          subtitle: 'New warnings from national weather agencies',
          value: alerts,
          onChanged:
              (on) => _setNotifications((
                alerts: on,
                rain: rain,
                follow: choices.follow,
              ), on),
        ),
        SettingsSwitch(
          icon: Icons.umbrella_outlined,
          title: 'Rain or snow soon',
          subtitle:
              'Within the hour, in places with a forecast for every minute. Not '
              'between ${clock(22)} and ${clock(7)}',
          value: rain,
          onChanged:
              (on) => _setNotifications((
                alerts: alerts,
                rain: on,
                follow: choices.follow,
              ), on),
        ),
        if (alerts || rain)
          SettingsSwitch(
            icon: Icons.near_me_outlined,
            title: 'Follow my location',
            subtitle:
                'Otherwise, notifications are about where you last opened the '
                'app',
            value: choices.follow && (access?.follow ?? false),
            onChanged:
                (on) =>
                    _setFollow((alerts: alerts, rain: rain, follow: on), on),
          ),
      ],
    );
  }
}
