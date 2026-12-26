import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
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
    final texts = format.texts;
    final now = forecast?.clock.local(ref.watch(nowProvider)());
    final hours = now == null ? const <AirQuality>[] : forecast!.airFrom(now);

    // Such as after a refresh that came without it.
    if (hours.isEmpty) {
      return SettingsPage(
        title: texts.airQuality,
        children: [Text(texts.airUnavailable)],
      );
    }
    final current = hours.first;

    return SettingsPage(
      title: texts.airQuality,
      children: [
        SettingsGroup(
          title: texts.overview,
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
        _Pollutants(current, selected: _selected),
        SettingsGroup(
          title: texts.next24Hours,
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
                    label: [hour, '${level.number}', texts.airLevel(level)],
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
      ],
    );
  }
}

/// What is in the air, the worst first. Those at the [selected] level come forward
/// as one card. The rest stay, because cards that come and go are hard to follow.
class _Pollutants extends StatelessWidget {
  const _Pollutants(this.air, {required this.selected});

  static const _gap = 2.0;

  final AirQuality air;
  final AirLevel? selected;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final pollutants = air.worstFirst;
    // Always next to each other, because of the order.
    final forward = selected == null ? null : air.pollutantsAt(selected!);

    return Section(
      title: switch (selected) {
        null => texts.inTheAir,
        final level when forward!.isEmpty => texts.nothingInTheAirAt(
          texts.inSentence(texts.airLevel(level)),
        ),
        final level => texts.inTheAirAt(texts.airLevel(level)),
      },
      child: Column(
        spacing: _gap,
        children: [
          for (final (i, pollutant) in pollutants.indexed)
            _card(
              context,
              isForward: forward?.contains(pollutant),
              isFirst: pollutant == (forward ?? pollutants).firstOrNull,
              isLast: pollutant == (forward ?? pollutants).lastOrNull,
              isTop: i == 0,
              isBottom: i == pollutants.length - 1,
              child: _PollutantRow(pollutant, air.amounts[pollutant]!),
            ),
        ],
      ),
    );
  }

  /// Neither forward nor back if [isForward] is null.
  Widget _card(
    BuildContext context, {
    required bool? isForward,
    required bool isFirst,
    required bool isLast,
    required bool isTop,
    required bool isBottom,
    required Widget child,
  }) {
    const outer = Radius.circular(20);
    const inner = Radius.circular(4);
    final joined = isForward ?? false;
    final color = context.colors.dialogTile;

    return AnimatedScale(
      scale: switch (isForward) {
        true => 1.035,
        false => 0.98,
        null => 1,
      },
      duration: Durations.medium4,
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: isForward ?? true ? 1 : 0.45,
        duration: Durations.medium2,
        child: AnimatedContainer(
          duration: Durations.medium2,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.vertical(
              top:
                  joined
                      ? (isFirst ? outer : Radius.zero)
                      : (isTop ? outer : inner),
              bottom:
                  joined
                      ? (isLast ? outer : Radius.zero)
                      : (isBottom ? outer : inner),
            ),
            // Fills the gap to the next one.
            boxShadow: [
              if (joined && !isLast)
                BoxShadow(color: color, offset: const Offset(0, _gap)),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _PollutantRow extends ConsumerWidget {
  const _PollutantRow(this.pollutant, this.amount);

  final Pollutant pollutant;
  final double amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final name = format.texts.pollutant(pollutant);
    final level = pollutant.levelOf(amount);
    final levelName = format.texts.airLevel(level);
    final small = TextStyle(fontSize: 12, color: context.colors.muted);

    return Spoken(
      label: [
        name,
        levelName,
        format.spokenConcentration(amount),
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
                  Text('$name (${pollutant.symbol})'),
                  Text(
                    '$levelName • ${format.concentration(amount)}',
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
