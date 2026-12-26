import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/l10n/l10n.dart';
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
            title: context.texts.allowNotificationsTitle,
            explanation: context.texts.allowNotificationsText,
          )
          : ref.read(notificationChoicesProvider.notifier).set(choices);

  Future<void> _setFollow(NotificationChoices choices, bool on) async {
    final texts = context.texts;
    final location = ref.read(deviceLocationProvider);
    if (!on) {
      return ref.read(notificationChoicesProvider.notifier).set(choices);
    }
    // Named as on the phone, or people would look for words that aren't there.
    final option = await location.alwaysOption() ?? texts.allowAlwaysOption;
    if (!await location.isAlwaysAllowed()) {
      if (!mounted) return;
      final goOn = await _dialog(
        texts.followTitle,
        texts.followText(option),
        action: texts.continueButton,
      );
      if (!goOn || !mounted) return;
    }
    await _turnOn(
      choices,
      ask: location.askAlways,
      isAllowed: location.isAlwaysAllowed,
      title: texts.allowAlwaysTitle,
      explanation: texts.allowAlwaysText(option),
    );
  }

  Future<void> _explain(
    String title,
    String text, {
    VoidCallback? onOpen,
  }) async {
    if (await _dialog(title, text, action: context.texts.openSettings)) {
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
                  child: Text(context.texts.notNow),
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
    final texts = format.texts;
    String clock(int hour) => format.time(DateTime.utc(2000, 1, 1, hour));

    final allowed = access?.notifications ?? false;
    final alerts = choices.alerts && allowed;
    final rain = choices.rain && allowed;

    return SettingsGroup(
      title: texts.notifications,
      trailing: IconButton(
        icon: Icon(Icons.info_outline, color: context.colors.dialogIcon),
        tooltip: texts.lateTitle,
        onPressed:
            () => _explain(texts.lateTitle, texts.lateText),
      ),
      children: [
        SettingsSwitch(
          icon: Icons.warning_amber,
          title: texts.weatherAlerts,
          subtitle: texts.newAlertsHint,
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
          title: texts.rainSoon,
          subtitle:
              texts.rainSoonHint(clock(22), clock(7)),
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
            title: texts.followLocation,
            subtitle:
                texts.followLocationHint,
            value: choices.follow && (access?.follow ?? false),
            onChanged:
                (on) =>
                    _setFollow((alerts: alerts, rain: rain, follow: on), on),
          ),
      ],
    );
  }
}
