import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';

import 'hourly_strip.dart';
import 'layout.dart';
import 'weather_icon.dart';

/// Later days start here, rather than in the middle of the night.
int morningOf(List<HourWeather> hours) {
  final index = hours.indexWhere((hour) => hour.time.hour >= 7);
  return index < 0 ? 0 : index;
}

/// Temperature, sky and chance of rain for each hour.
class HourForecast extends ConsumerWidget {
  const HourForecast({
    required this.hours,
    required this.now,
    required this.isNightAt,
    this.isToday = true,
    super.key,
  });

  final List<HourWeather> hours;

  /// The local time at the forecast's location.
  final DateTime now;
  final bool Function(DateTime time) isNightAt;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final colors = context.colors;

    return Section(
      title: context.texts.hourlyForecast,
      child: WeatherCard(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: HourlyStrip(
          count: hours.length,
          itemWidth: 54,
          gap: 12,
          padding: 10,
          firstVisible: isToday ? 0 : morningOf(hours),
          itemBuilder: (context, i) {
            final hour = hours[i];
            return Spoken(
              label: [
                format.hour(hour.time, now: now),
                format.temperature(hour.temp),
                format.texts.sky(hour.sky),
                if (hour.pop >= 0.1) format.spokenChance(hour.pop),
              ],
              child: Column(
                children: [
                  Text(
                    format.temperature(hour.temp),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Visibility(
                    visible: hour.pop >= 0.1,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Text(
                      format.chance(hour.pop),
                      style: TextStyle(color: colors.rain, fontSize: 12),
                    ),
                  ),
                  WeatherIcon(
                    hour.sky.icon,
                    size: 45,
                    night: isNightAt(hour.time),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    format.hour(hour.time, now: now),
                    style: TextStyle(color: colors.muted, fontSize: 12),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
