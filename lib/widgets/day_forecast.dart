import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/screens/forecast_screen.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'layout.dart';

/// One row per day. Tapping one opens it.
class DayForecast extends StatelessWidget {
  const DayForecast({required this.days, required this.now, super.key});

  final List<DayWeather> days;

  /// The local time at the forecast's location.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    const outer = Radius.circular(12);
    const inner = Radius.circular(5);

    return Section(
      title: '${days.length}-day forecast',
      child: LayoutBuilder(
        builder: (context, constraints) {
          // What the width amounts to once the text size is accounted for.
          final room = constraints.maxWidth / context.textScale;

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
                  child: InkWell(
                    onTap:
                        () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ForecastScreen(initialIndex: i),
                          ),
                        ),
                    child: _DayRow(day: day, now: now, room: room),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DayRow extends ConsumerWidget {
  const _DayRow({required this.day, required this.now, required this.room});

  final DayWeather day;
  final DateTime now;
  final double room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final scale = context.textScale;
    final stacked = room < 250;

    final date = Text(
      formatDay(
        day.date,
        room < 340 ? DayStyle.short : DayStyle.medium,
        now: now,
      ),
    );
    final chance = Text(
      day.pop < 0.1 ? '' : formatChance(day.pop),
      textAlign: TextAlign.end,
      maxLines: 1,
      style: TextStyle(color: context.colors.rain, fontSize: 13),
    );
    final icon = Image.asset(weatherIcon(day.sky.icon), scale: 2.2);
    final temperatures = HighLow(
      max: format.temperature(day.max),
      min: format.temperature(day.min),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child:
          stacked
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  date,
                  Row(
                    spacing: 6,
                    children: [icon, chance, Expanded(child: temperatures)],
                  ),
                ],
              )
              : Row(
                children: [
                  Expanded(child: date),
                  // Fixed widths line the columns up from row to row.
                  SizedBox(width: 40 * scale, child: chance),
                  const SizedBox(width: 6),
                  icon,
                  // Less on the narrowest phones, to keep the date on one line.
                  SizedBox(width: room < 300 ? 6 : 16),
                  SizedBox(width: 80 * scale, child: temperatures),
                ],
              ),
    );
  }
}
