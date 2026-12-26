import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/weather_alert.dart';
import 'package:climora/screens/alerts_screen.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'layout.dart';

/// The first alert, and how many more there are. Tapping it opens them all.
class AlertCard extends ConsumerWidget {
  const AlertCard({required this.alerts, required this.now, super.key});

  static final _sentenceEnd = RegExp(r'[.!?](?= |$)');

  /// At least one.
  final List<WeatherAlert> alerts;

  /// The local time at the forecast's location.
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final texts = format.texts;
    final color = context.colors.onAlert;
    final alert = alerts.first;
    final more = alerts.length - 1;
    final when = _describeWhen(alert, format);
    final preview = alert.preview;

    return Material(
      color: context.colors.alert,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      // So the whole sentence belongs to the button.
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const AlertsScreen()),
                ),
            child: Spoken(
              label: [
                texts.weatherAlert,
                alert.event,
                // Only the first sentence, because nothing cuts off speech.
                preview.split(_sentenceEnd).first,
                when,
                if (more > 0) texts.moreAlerts(more),
              ],
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(alertIcon(alert.tags), color: color),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            alert.event,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: color,
                            ),
                          ),
                          if (preview.isNotEmpty)
                            Text(
                              preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, color: color),
                            ),
                          Text(
                            more > 0 ? '$when · +${texts.moreAlerts(more)}' : when,
                            style: TextStyle(fontSize: 14, color: color),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: color),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _describeWhen(WeatherAlert alert, WeatherFormat format) =>
      alert.isInForce(now)
          ? format.texts.untilTime(format.moment(alert.end, now: now))
          : format.texts.fromTime(format.moment(alert.start, now: now));
}
