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
import 'package:climora/widgets/air_icons.dart';
import 'package:climora/widgets/air_wheel.dart';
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

  /// The slice of the wheel that the user tapped.
  AirLevel? _selected;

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
    final pollutants = current.worstFirst;
    bool isSelected(Pollutant pollutant) =>
        pollutant.levelOf(current.amounts[pollutant]!) == _selected;

    return SettingsPage(
      title: 'Air quality',
      children: [
        SettingsGroup(
          title: 'Now',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: AirSummary(
                current,
                picture: AirWheel(
                  current,
                  selected: _selected,
                  onSelect: (level) => setState(() => _selected = level),
                ),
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
                        _Badge(
                          level,
                          icon:
                              (size) => AirIcon.level(
                                level,
                                size: size,
                                color: onAirColor,
                              ),
                        ),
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
          title: switch (_selected) {
            null => 'What is in the air',
            final level when pollutants.any(isSelected) =>
              'What is in the air • ${level.label}',
            final level => 'Nothing in the air is ${level.label.toLowerCase()}',
          },
          // They all stay, because cards that come and go are hard to follow.
          wrap:
              (i, row) => _Emphasis(
                _selected == null ? null : isSelected(pollutants[i]),
                child: row,
              ),
          children: [
            for (final pollutant in pollutants)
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
            // The colour is the level, which the text says too.
            _Badge(
              level,
              icon:
                  (size) => AirIcon.pollutant(
                    pollutant,
                    size: size,
                    color: onAirColor,
                  ),
            ),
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

/// Brings a row forward, or lets it step back. Neither if [selected] is null.
class _Emphasis extends StatelessWidget {
  const _Emphasis(this.selected, {required this.child});

  final bool? selected;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: switch (selected) {
      true => 1.035,
      false => 0.98,
      null => 1,
    },
    duration: Durations.medium4,
    curve: Curves.easeOutBack,
    child: AnimatedOpacity(
      opacity: selected ?? true ? 1 : 0.45,
      duration: Durations.medium2,
      child: child,
    ),
  );
}

/// An icon on the colour of a level.
class _Badge extends StatelessWidget {
  const _Badge(this.level, {required this.icon});

  final AirLevel level;
  final Widget Function(double size) icon;

  @override
  Widget build(BuildContext context) {
    final size = 34 * context.textScale.clamp(1.0, 2.0);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: airColor(level), shape: BoxShape.circle),
      child: icon(size * 0.65),
    );
  }
}
