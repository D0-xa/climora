import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/weather_alert.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/linked_text.dart';
import 'package:climora/widgets/settings_group.dart';

/// Every alert for the place on screen, in the agency's own words.
class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    // Alerts end, and "18:00" becomes "Sat 18:00", while the page is open.
    _clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final forecast = ref.watch(forecastProvider).forecast;
    final format = ref.watch(formatProvider);
    final now = forecast?.clock.local(ref.watch(nowProvider)());
    final alerts =
        now == null ? const <WeatherAlert>[] : forecast!.alertsAt(now);

    return SettingsPage(
      title: context.texts.weatherAlerts,
      children: [
        if (alerts.isEmpty) Text(context.texts.alertsOver),
        for (final alert in alerts) _Alert(alert, now: now!, format: format),
        // So nobody takes a missing alert as a sign that it is safe.
        Text(
          context.texts.alertsNote,
          style: TextStyle(fontSize: 12, color: context.colors.muted),
        ),
      ],
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert(this.alert, {required this.now, required this.format});

  final WeatherAlert alert;
  final DateTime now;
  final WeatherFormat format;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 13, color: context.colors.muted);
    final texts = format.texts;
    final end = format.moment(alert.end, now: now);

    return Material(
      color: context.colors.dialogTile,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  backgroundColor: context.colors.alert,
                  foregroundColor: context.colors.onAlert,
                  child: Icon(alertIcon(alert.tags)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          alert.event,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        alert.isInForce(now)
                            ? texts.inForceUntil(end)
                            : texts.fromUntil(
                              format.moment(alert.start, now: now),
                              end,
                            ),
                        style: muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            for (final part in alert.texts) LinkedText(part),
            if (alert.sender.isNotEmpty)
              Text(texts.issuedBy(alert.sender), style: muted),
          ],
        ),
      ),
    );
  }
}
