import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/screens/forecast_screen.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';

import 'layout.dart';
import 'weather_icon.dart';

/// One row per day. Tapping one opens it.
class DayForecast extends ConsumerWidget {
  const DayForecast({required this.days, required this.now, super.key});

  final List<DayWeather> days;

  /// The local time at the forecast's location.
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    const outer = Radius.circular(12);
    const inner = Radius.circular(5);

    return Section(
      title: context.texts.dayForecast(days.length),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = _Columns.fit(
            context,
            width: constraints.maxWidth - 2 * _DayRow.padding,
            days: days,
            now: now,
            format: format,
          );

          return Column(
            spacing: 4,
            children: [
              for (final (i, day) in days.indexed)
                Material(
                  color: context.colors.card,
                  borderRadius: BorderRadius.vertical(
                    top: i == 0 ? outer : inner,
                    bottom: i == days.length - 1 ? outer : inner,
                  ),
                  clipBehavior: Clip.antiAlias,
                  // So the whole sentence belongs to the button.
                  child: MergeSemantics(
                    child: Semantics(
                      button: true,
                      child: InkWell(
                        onTap:
                            () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ForecastScreen(initialIndex: i),
                              ),
                            ),
                        child: Spoken(
                          label: describeDay(day, format, now: now),
                          child: _DayRow(
                            day: day,
                            now: now,
                            format: format,
                            columns: columns,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A day as one sentence, for screen readers.
List<String> describeDay(
  DayWeather day,
  WeatherFormat format, {
  required DateTime now,
}) => [
  format.day(day.date, DayStyle.long, now: now),
  format.texts.sky(day.sky),
  format.texts.inSentence(format.texts.highOf(format.temperature(day.max))),
  format.texts.inSentence(format.texts.lowOf(format.temperature(day.min))),
  if (day.pop >= 0.1) format.spokenChance(day.pop),
];

/// Where things go in a row. Shared by all rows, so the icons line up.
///
/// The icons sit two thirds of the way across the card, and move only as far as
/// the longest date or the temperatures need them to.
class _Columns {
  const _Columns({
    required this.dayStyle,
    required this.date,
    required this.chance,
    this.stacked = false,
  });

  factory _Columns.fit(
    BuildContext context, {
    required double width,
    required List<DayWeather> days,
    required DateTime now,
    required WeatherFormat format,
  }) {
    final text = Theme.of(context).textTheme.bodyMedium!;
    double widest(Iterable<String> texts, [TextStyle? style]) => texts
        .map((t) => textWidth(context, t, text.merge(style)))
        .reduce(math.max);

    final chance = widest([format.percent(100)], _DayRow.chanceStyle);
    final temperatures = widest([
      for (final day in days)
        '${format.temperature(day.max)}/${format.temperature(day.min)}',
    ]);
    final beforeIcon = chance + _DayRow.iconGap;
    final cardWidth = width + 2 * _DayRow.padding;
    final preferred =
        cardWidth * 2 / 3 - _DayRow.padding - _DayRow.iconSize / 2 - beforeIcon;
    final most = width - temperatures - _gap - _DayRow.iconSize - beforeIcon;

    for (final (style, limit) in [
      // Full day names are worth moving the icons for, but only a little.
      (DayStyle.medium, math.min(most, preferred + 24)),
      (DayStyle.short, most),
    ]) {
      final needed =
          _gap + widest(days.map((d) => format.day(d.date, style, now: now)));
      if (needed <= limit) {
        return _Columns(
          dayStyle: style,
          date: math.min(most, math.max(preferred, needed)),
          chance: chance,
        );
      }
    }
    return _Columns(
      dayStyle: DayStyle.medium,
      date: width,
      chance: chance,
      stacked: true,
    );
  }

  /// The least space after the date and before the temperatures.
  static const _gap = 8.0;

  final DayStyle dayStyle;

  /// Width of everything before the chance of rain.
  final double date;
  final double chance;

  /// Whether the date needs a line of its own.
  final bool stacked;
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.now,
    required this.format,
    required this.columns,
  });

  static const padding = 12.0;
  static const iconSize = 46.0;
  static const iconGap = 6.0;
  static const chanceStyle = TextStyle(fontSize: 13);

  final DayWeather day;
  final DateTime now;
  final WeatherFormat format;
  final _Columns columns;

  @override
  Widget build(BuildContext context) {
    final date = Text(format.day(day.date, columns.dayStyle, now: now));
    final chance = SizedBox(
      width: columns.chance,
      child: Text(
        day.pop < 0.1 ? '' : format.chance(day.pop),
        textAlign: TextAlign.end,
        maxLines: 1,
        style: chanceStyle.copyWith(color: context.colors.rain),
      ),
    );
    final icon = WeatherIcon(day.sky.icon, size: iconSize);
    final temperatures = Expanded(
      child: HighLow(
        max: format.temperature(day.max),
        min: format.temperature(day.min),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: padding),
      child:
          columns.stacked
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  date,
                  Row(spacing: iconGap, children: [icon, chance, temperatures]),
                ],
              )
              : Row(
                children: [
                  SizedBox(width: columns.date, child: date),
                  chance,
                  const SizedBox(width: iconGap),
                  icon,
                  temperatures,
                ],
              ),
    );
  }
}
