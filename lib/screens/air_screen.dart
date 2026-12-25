import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/air_text.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';
import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/hourly_strip.dart';
import 'package:climora/widgets/layout.dart';
import 'package:climora/widgets/settings_group.dart';

/// The air now, over the next 24 hours, and what is in it.
class AirScreen extends ConsumerStatefulWidget {
  const AirScreen({super.key});

  @override
  ConsumerState<AirScreen> createState() => _AirScreenState();
}

class _AirScreenState extends ConsumerState<AirScreen> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    // Moves on to the next hour while the page is open.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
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
    final hours = now == null ? const <AirQuality>[] : forecast!.airFrom(now);

    // Such as after a refresh that came without it.
    if (hours.isEmpty) {
      return const SettingsPage(
        title: 'Air quality',
        children: [Text("Air quality isn't available right now.")],
      );
    }
    final current = hours.first;

    return SettingsPage(
      title: 'Air quality',
      children: [
        SettingsGroup(
          title: 'Now',
          children: [
            Spoken(
              label: describeAir(current),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AirSummary(current),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Next 24 hours',
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: HourlyStrip(
                count: hours.length.clamp(0, 24),
                itemWidth: 42,
                gap: 14,
                padding: 10,
                itemBuilder: (context, i) {
                  final AirQuality(:time, :level) = hours[i];
                  final hour = format.hour(time, now: now!);
                  return Spoken(
                    label: [hour, '${level.number}', level.label],
                    child: Column(
                      spacing: 6,
                      children: [
                        _LevelBadge(level),
                        Text(
                          hour,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            color: context.colors.muted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'What is in the air',
          children: [
            for (final pollutant in current.worstFirst)
              _PollutantRow(pollutant, current.amounts[pollutant]!),
          ],
        ),
      ],
    );
  }
}

class _PollutantRow extends StatelessWidget {
  const _PollutantRow(this.pollutant, this.amount);

  final Pollutant pollutant;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final level = pollutant.levelOf(amount);
    final small = TextStyle(fontSize: 12, color: context.colors.muted);

    return Spoken(
      label: [
        pollutant.label,
        level.label,
        formatAmount(
          amount,
        ).replaceFirst('µg/m³', 'micrograms per cubic metre'),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            _LevelBadge(level),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${pollutant.label} (${pollutant.symbol})'),
                  Text(
                    '${level.label} • ${formatAmount(amount)}',
                    style: small,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The level's number on its colour.
class _LevelBadge extends StatelessWidget {
  const _LevelBadge(this.level);

  final AirLevel level;

  @override
  Widget build(BuildContext context) {
    final size = 30 * context.textScale.clamp(1.0, 2.0);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: airColor(level), shape: BoxShape.circle),
      child: Text(
        '${level.number}',
        style: const TextStyle(fontSize: 14, color: onAirColor),
      ),
    );
  }
}
