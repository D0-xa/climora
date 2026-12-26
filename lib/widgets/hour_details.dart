import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'hour_forecast.dart' show morningOf;
import 'hourly_strip.dart';
import 'layout.dart';

enum _Detail {
  precipitation(Icons.cloudy_snowing),
  wind(Icons.navigation),
  humidity(Icons.water_drop);

  const _Detail(this.icon);

  final IconData icon;

  String name(AppText texts) => switch (this) {
    precipitation => texts.precipitation,
    wind => texts.wind,
    humidity => texts.humidity,
  };
}

/// Hour by hour precipitation, wind or humidity, whichever is picked.
class HourDetails extends ConsumerStatefulWidget {
  const HourDetails({
    required this.day,
    required this.now,
    this.isToday = true,
    super.key,
  });

  final DayWeather day;

  /// The local time at the forecast's location.
  final DateTime now;
  final bool isToday;

  @override
  ConsumerState<HourDetails> createState() => _HourDetailsState();
}

class _HourDetailsState extends ConsumerState<HourDetails> {
  _Detail _selected = _Detail.precipitation;

  List<HourWeather> get _hours => widget.day.hours;

  @override
  Widget build(BuildContext context) {
    final format = ref.watch(formatProvider);
    final texts = format.texts;
    final day = widget.day;

    final (heading, value, unit, item) = switch (_selected) {
      _Detail.precipitation => (
        widget.isToday ? texts.todaysAmount : texts.dayAmount,
        format.precipitation(day.precipitation),
        ' ${format.precipitationUnit}',
        _precipitation,
      ),
      _Detail.wind => (
        widget.isToday ? texts.todaysHigh : texts.dayHigh,
        format.windSpeed(day.conditions.windSpeed),
        ' ${format.speedUnit} • ${texts.windStrength(day.conditions.windSpeed)}',
        _wind,
      ),
      _Detail.humidity => (
        widget.isToday ? texts.todaysAverage : texts.dayAverage,
        '${day.conditions.humidity.round()}',
        format.percentSign,
        _humidity,
      ),
    };
    final isDry =
        _selected == _Detail.precipitation &&
        _hours.every((hour) => hour.precipitation == 0 && hour.pop == 0);

    return Section(
      title: texts.hourlyDetails,
      child: WeatherCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final detail in _Detail.values) _button(context, detail),
                ],
              ),
            ),
            const SizedBox(height: 12),
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    heading,
                    style: TextStyle(fontSize: 12, color: context.colors.muted),
                  ),
                  Text.rich(
                    TextSpan(
                      text: value,
                      style: const TextStyle(fontSize: 24),
                      children: [
                        TextSpan(
                          text: unit,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (isDry)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: Text(
                    texts.noPrecipitation,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: context.colors.muted),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            HourlyStrip(
              // Shared by all three, so switching between them keeps the scroll
              // position. Another day starts over.
              key: ValueKey(day.date),
              count: _hours.length,
              itemWidth: 42,
              gap: 14,
              firstVisible: widget.isToday ? 0 : morningOf(_hours),
              itemBuilder:
                  (context, i) => Spoken(
                    label: _describe(format, _hours[i]),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        ...item(context, format, _hours[i]),
                        _label(
                          context,
                          format.hour(_hours[i].time, now: widget.now),
                        ),
                      ],
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _describe(WeatherFormat format, HourWeather hour) => [
    format.hour(hour.time, now: widget.now),
    ...switch (_selected) {
      _Detail.precipitation => [
        format.spokenChance(hour.pop),
        if (hour.precipitation > 0)
          '${_spokenAmount(format, hour.precipitation)} '
              '${format.spokenPrecipitationUnit}',
      ],
      _Detail.wind => [
        '${format.windSpeed(hour.windSpeed)} ${format.spokenSpeedUnit}',
        format.texts.windDirection(hour.windDegrees),
      ],
      _Detail.humidity => [
        format.texts.humidityOf(format.percent(hour.humidity)),
      ],
    },
  ];

  static String _spokenAmount(WeatherFormat format, double mm) {
    final amount = format.hourlyPrecipitation(mm);
    return amount.startsWith('<')
        ? format.texts.lessThan(amount.substring(1))
        : amount;
  }

  Widget _button(BuildContext context, _Detail detail) {
    final colors = context.colors;
    final selected = detail == _selected;
    final icon = Icon(detail.icon, color: colors.chipText);

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _selected = detail),
          label: Text(detail.name(context.texts)),
          icon:
              detail == _Detail.wind
                  ? Transform.rotate(angle: math.pi / 4, child: icon)
                  : icon,
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            side:
                selected
                    ? BorderSide.none
                    : BorderSide(color: colors.chipBorder, width: 0.8),
            backgroundColor: selected ? colors.chip : null,
            foregroundColor: colors.chipText,
            padding: const EdgeInsets.only(left: 10, right: 16),
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text, {bool strong = false}) =>
      Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          color: strong ? null : context.colors.muted,
        ),
      );

  List<Widget> _precipitation(
    BuildContext context,
    WeatherFormat format,
    HourWeather hour,
  ) {
    final likely = hour.pop > 0.19;
    final amount = hour.precipitation;

    return [
      if (amount > 0) _label(context, format.hourlyPrecipitation(amount)),
      Container(
        width: 32,
        height: 8 + amount.clamp(0, 8) * 6,
        decoration: BoxDecoration(
          color:
              likely
                  ? Color.lerp(
                    const Color(0xffecf2fe),
                    const Color(0xff5c9afe),
                    hour.pop,
                  )
                  : null,
          border: Border.all(
            width: likely ? 0.8 : 0.6,
            color: likely ? const Color(0xff0362b0) : context.colors.muted,
          ),
          borderRadius: BorderRadius.circular((5 + amount * 1.5).clamp(5, 10)),
        ),
      ),
      _label(context, format.chance(hour.pop), strong: true),
    ];
  }

  List<Widget> _wind(
    BuildContext context,
    WeatherFormat format,
    HourWeather hour,
  ) => [
    // The strip clips its edges, and a turned arrow reaches past its own.
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Transform.rotate(
        angle: hour.windDegrees * math.pi / 180,
        child: Image.asset(
          windImage(hour.windSpeed, dark: context.isDark),
          width: 38,
          height: 38,
        ),
      ),
    ),
    _label(context, format.windSpeed(hour.windSpeed), strong: true),
  ];

  List<Widget> _humidity(
    BuildContext context,
    WeatherFormat format,
    HourWeather hour,
  ) {
    final fraction = (hour.humidity / 100).clamp(0.0, 1.0);
    return [
      _label(context, format.percent(hour.humidity), strong: true),
      Container(
        width: 32,
        height: 82 * fraction,
        decoration: BoxDecoration(
          color: humidityColor(fraction),
          border: Border.all(color: Colors.orange.shade700),
          borderRadius: BorderRadius.circular(24 * fraction),
        ),
      ),
    ];
  }
}
