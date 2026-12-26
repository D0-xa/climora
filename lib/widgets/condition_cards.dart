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

import 'custom_shapes.dart';
import 'layout.dart';
import 'reveal.dart';
import 'sun_path.dart';

const _gaugeSize = 56.0;

/// A reading with its picture beside it and a description underneath.
class _ReadingCard extends StatelessWidget {
  const _ReadingCard({
    required this.title,
    required this.value,
    required this.caption,
    required this.gauge,
    this.unit = '',
    this.spoken,
  });

  final String title;
  final String value;
  final String unit;
  final String caption;
  final Widget gauge;

  /// For a screen reader, if it is not the same as what is shown.
  final String? spoken;

  @override
  Widget build(BuildContext context) => Spoken(
    label: [title, spoken ?? '$value$unit, $caption'],
    child: _card(context),
  );

  Widget _card(BuildContext context) => WeatherCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            Expanded(
              // Shrinks a long value, such as 1,013, on a narrow card.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: value,
                    children: [
                      TextSpan(
                        text: unit,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            gauge,
          ],
        ),
        const SizedBox(height: 8),
        Text(
          caption,
          style: TextStyle(fontSize: 12, color: context.colors.muted),
        ),
      ],
    ),
  );
}

/// Labels the two ends of a gauge.
class _Scale extends StatelessWidget {
  const _Scale({
    required this.top,
    required this.child,
    this.bottom,
    this.inset = 0,
  });

  final String top;
  final String? bottom;

  /// Room taken by a [_LevelMarker], so the labels centre on the gauge itself.
  final double inset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(left: inset),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        label(top),
        child,
        if (bottom case final bottom?) label(bottom),
      ],
    );
  }
}

/// Points at how full the gauge beside it is.
class _LevelMarker extends StatelessWidget {
  const _LevelMarker({required this.level, required this.child});

  static const width = 12.0;
  static const _size = 18.0;

  final double level;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: _gaugeSize,
        width: width,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Centred on the surface of the fill beside it.
            Positioned(
              left: (width - _size) / 2,
              top: _gaugeSize * (1 - level) - _size / 2,
              child: Icon(
                Icons.arrow_right_rounded,
                size: _size,
                color: context.colors.muted,
              ),
            ),
          ],
        ),
      ),
      child,
    ],
  );
}

class WindCard extends ConsumerWidget {
  const WindCard(this.conditions, {this.title, super.key});

  final Conditions conditions;

  /// If not the usual one.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final speed = conditions.windSpeed;
    final strength = format.texts.windStrength(speed);
    final direction = format.texts.windDirection(conditions.windDegrees);

    return _ReadingCard(
      title: title ?? format.texts.wind,
      value: format.windSpeed(speed),
      unit: ' ${format.speedUnit}',
      caption: '$strength • $direction',
      spoken:
          '${format.windSpeed(speed)} ${format.spokenSpeedUnit}, '
          '$strength, $direction',
      gauge: _Scale(
        top: format.texts.northLetter,
        child: Reveal(
          values: [conditions.windDegrees],
          period: 360,
          builder:
              (context, values) => Transform.rotate(
                angle: values.single * math.pi / 180,
                child: Image.asset(
                  windImage(speed, dark: context.isDark),
                  width: _gaugeSize,
                  height: _gaugeSize,
                ),
              ),
        ),
      ),
    );
  }
}

class HumidityCard extends ConsumerWidget {
  const HumidityCard(this.conditions, {this.title, super.key});

  final Conditions conditions;

  /// If not the usual one.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);

    return _ReadingCard(
      title: title ?? format.texts.humidity,
      value: '${conditions.humidity.round()}',
      unit: format.percentSign,
      caption: format.texts.dewPoint(format.temperature(conditions.dewPoint)),
      gauge: _Scale(
        top: '100',
        bottom: '0',
        inset: _LevelMarker.width,
        child: Reveal(
          values: [(conditions.humidity / 100).clamp(0, 1)],
          builder: (context, values) {
            final level = values.single;
            return _LevelMarker(
              level: level,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: _Fill(
                  width: 28,
                  level: level,
                  color: humidityColor(level),
                  background: const Color(0xfffde5aa),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class UvCard extends StatelessWidget {
  const UvCard(this.conditions, {this.title, super.key});

  final Conditions conditions;

  /// If not the usual one.
  final String? title;

  @override
  Widget build(BuildContext context) {
    return _ReadingCard(
      title: title ?? context.texts.uvIndex,
      value: '${conditions.uvi.round()}',
      caption: context.texts.uvLevel(UvLevel.of(conditions.uvi)),
      gauge: _Scale(
        top: '11+',
        bottom: '0',
        inset: _LevelMarker.width,
        child: Reveal(
          values: [(conditions.uvi / 11).clamp(0, 1)],
          builder: (context, values) {
            final level = values.single;
            final color = UvLevel.of(level * 11).color;
            return _LevelMarker(
              level: level,
              child: ClipPath(
                clipper: ScallopedClipper(),
                child: _Fill(
                  width: _gaugeSize,
                  level: level,
                  color: color,
                  background: color.withValues(alpha: 0.4),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Fill extends StatelessWidget {
  const _Fill({
    required this.width,
    required this.level,
    required this.color,
    required this.background,
  });

  final double width;
  final double level;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: _gaugeSize,
    color: background,
    alignment: Alignment.bottomCenter,
    child: FractionallySizedBox(
      heightFactor: level,
      widthFactor: 1,
      child: ColoredBox(color: color),
    ),
  );
}

class PressureCard extends ConsumerWidget {
  const PressureCard(this.conditions, {super.key});

  /// The ends of the gauge, in hPa. Most weather falls between them. Beyond
  /// them, as in a strong storm, the gauge stays at its end.
  static const _low = 950;
  static const _high = 1050;

  final Conditions conditions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);

    return _ReadingCard(
      title: format.texts.pressure,
      value: format.pressure(conditions.pressure),
      caption: format.pressureUnit,
      spoken:
          '${format.pressure(conditions.pressure)} '
          '${format.spokenPressureUnit}',
      gauge: Reveal(
        values: [((conditions.pressure - _low) / (_high - _low)).clamp(0, 1)],
        builder:
            (context, values) => CustomPaint(
              size: const Size.square(_gaugeSize),
              painter: DialPainter(
                level: values.single,
                needleColor:
                    context.isDark ? context.colors.muted : Colors.black,
                trackColor: Colors.blue.shade100,
                fillColor: Colors.lightBlue,
              ),
            ),
      ),
    );
  }
}

/// When the sun rises and sets, and where it is now. At night the moon takes
/// its place.
class SunCard extends ConsumerWidget {
  const SunCard(
    this.conditions, {
    this.now,
    this.isSouthern = false,
    super.key,
  });

  final Conditions conditions;

  /// The moon is upside down south of the equator.
  final bool isSouthern;

  /// The local time there. Null for a day other than today, which is shown from
  /// its start, at midnight.
  final DateTime? now;

  /// Other days have nothing filled in yet, so they show all of it faintly.
  static const _otherDayTint = 0.35;

  static double _fractionOfDay(DateTime time) =>
      (time.hour * 60 + time.minute) / (24 * 60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Conditions(:sunrise, :sunset) = conditions;
    final format = ref.watch(formatProvider);

    final texts = format.texts;
    final label =
        sunrise == null || sunset == null
            ? [texts.noSun]
            : [
              texts.sunriseAt(format.time(sunrise)),
              texts.inSentence(texts.sunsetAt(format.time(sunset))),
            ];

    return Spoken(
      label: label,
      child: WeatherCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(texts.sunriseAndSunset),
            const SizedBox(height: 8),
            if (sunrise == null || sunset == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  texts.noSun,
                  style: TextStyle(color: context.colors.muted),
                ),
              )
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: _chart(context, format, sunrise, sunset),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chart(
    BuildContext context,
    WeatherFormat format,
    DateTime sunrise,
    DateTime sunset,
  ) {
    final colors = context.colors;
    final rise = _fractionOfDay(sunrise);
    final length = (sunset.difference(sunrise).inMinutes / (24 * 60)).clamp(
      0.01,
      0.99,
    );

    return Reveal(
      values: [
        now == null ? 0 : _fractionOfDay(now!),
        rise,
        length,
        now == null ? _otherDayTint : 0,
      ],
      // Only the sun or moon travels the first time, not the curve.
      initial: [0, rise, length, 0],
      builder: (context, values) {
        final [now, rise, length, tint] = values;
        return Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            AspectRatio(
              aspectRatio: SunPath.aspectRatio,
              child: CustomPaint(
                painter: SunPathPainter(
                  now: now,
                  tint: tint,
                  sunrise: rise,
                  dayLength: length,
                  noonColor: colors.noon,
                  horizonColor: colors.horizon,
                  duskColor: colors.dusk,
                  nightColor: colors.night,
                  lineColor: colors.outline,
                  moonColor: colors.moon,
                  moonPhase: conditions.moonPhase,
                  isSouthern: isSouthern,
                ),
              ),
            ),
            SunTimes(
              sunrise: format.time(sunrise),
              sunset: format.time(sunset),
              riseAt: rise,
              dayLength: length,
            ),
          ],
        );
      },
    );
  }
}
