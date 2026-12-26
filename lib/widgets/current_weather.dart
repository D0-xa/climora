import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soft_edge_blur/soft_edge_blur.dart';

import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'layout.dart';
import 'snowfall.dart';
import 'stars.dart';
import 'weather_icon.dart';

/// The top of the main screen: search, the weather now, and a picture of it.
class CurrentWeatherHeader extends StatelessWidget {
  const CurrentWeatherHeader(
    this.forecast, {
    required this.search,
    required this.age,
    this.isUpdating = false,
    super.key,
  });

  final Forecast forecast;

  /// The search bar.
  final Widget search;

  /// How long ago [forecast] was fetched.
  final Duration age;

  /// Whether newer weather is on its way.
  final bool isUpdating;

  /// At least this tall, so the picture has room below the text.
  static double minHeight(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return math.min(440, math.min(screen.width / 1.12, screen.height * 0.55));
  }

  @override
  Widget build(BuildContext context) {
    final sky = forecast.current.sky.id;
    final dark = context.isDark;
    // Large text runs further down, so this keeps it above the busy part of the
    // picture.
    final clearance = 32 + 130 * (context.textScale - 1).clamp(0.0, 1.0);

    return Stack(
      children: [
        // Behind the text and only as tall as it needs, so large text pushes
        // the picture down instead of running out of room.
        Positioned.fill(
          child: SoftEdgeBlur(
            edges: [
              EdgeBlur(
                type: EdgeType.bottomEdge,
                size: 20,
                sigma: 8,
                tintColor: skyColor(sky, dark: dark),
                controlPoints: [
                  ControlPoint(position: 0.1, type: ControlPointType.visible),
                  ControlPoint(position: 1, type: ControlPointType.transparent),
                ],
              ),
            ],
            child: Image.asset(
              skyImage(sky, dark: dark),
              filterQuality: FilterQuality.high,
              // Otherwise blank until another picture has been read.
              gaplessPlayback: true,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ),
        ),
        if (dark && isClear(sky)) const Positioned.fill(child: Stars()),
        if (isSnow(sky)) Positioned.fill(child: Snowfall(id: sky)),
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: double.infinity,
            minHeight: minHeight(context),
          ),
          child: SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, clearance),
                  child: Column(
                    spacing: 20,
                    children: [search, _CurrentWeather(
                        forecast,
                        age:
                            isUpdating && age >= const Duration(minutes: 10)
                                ? context.texts.updating
                                : context.texts.age(age),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CurrentWeather extends ConsumerWidget {
  const _CurrentWeather(this.forecast, {required this.age});

  final Forecast forecast;
  /// How old the weather is, in words.
  final String age;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formatProvider);
    final texts = format.texts;
    final colors = context.colors;
    final Forecast(:city, :current, :days) = forecast;
    final today = days.first;
    final heading = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(color: colors.heading);
    final detail = TextStyle(color: colors.muted);

    final temperature = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                format.temperature(current.temp),
                style: TextStyle(
                  color: colors.heading,
                  fontSize: 72,
                  // Matches the high and low on the day screen.
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                ),
              ),
              WeatherIcon(current.sky.icon, size: 71, night: context.isDark),
            ],
          ),
        ),
        Text(
          texts.highAndLow(
            format.temperature(today.max),
            format.temperature(today.min),
          ),
          style: detail,
        ),
      ],
    );

    return Spoken(
      label: [
        texts.city(city),
        city.region,
        age,
        format.temperature(current.temp),
        texts.sky(current.sky),
        for (final part in [
          texts.feelsLike(format.temperature(current.feelsLike)),
          texts.highOf(format.temperature(today.max)),
          texts.lowOf(format.temperature(today.min)),
        ])
          texts.inSentence(part),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              age,
              if (city.region.isNotEmpty) city.region,
            ].join(' • '),
            style: heading,
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide =
                  constraints.maxWidth / context.textScale >= 250;
              final description = Column(
                crossAxisAlignment:
                    sideBySide
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                children: [
                  Text(
                    texts.sky(current.sky),
                    style: heading,
                    textAlign: sideBySide ? TextAlign.end : TextAlign.start,
                  ),
                  Text(
                    texts.feelsLike(format.temperature(current.feelsLike)),
                    style: detail,
                    textAlign: sideBySide ? TextAlign.end : TextAlign.start,
                  ),
                ],
              );

              if (!sideBySide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [temperature, description],
                );
              }
              return Row(
                spacing: 12,
                children: [
                  // The numbers take the space they need, up to a limit.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.62,
                    ),
                    child: temperature,
                  ),
                  Expanded(child: description),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
