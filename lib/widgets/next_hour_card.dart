import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:climora/format/weather_format.dart';
import 'package:climora/models/next_hour.dart';
import 'package:climora/theme/climora_colors.dart';

import 'layout.dart';

/// Says when rain or snow starts or stops, with a bar for every minute.
class NextHourCard extends StatelessWidget {
  const NextHourCard(this.nextHour, {super.key});

  final NextHour nextHour;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = describeNextHour(nextHour);
    final length = nextHour.minutes.length;
    final label = TextStyle(fontSize: 12, color: colors.muted);

    return Spoken(
      label: [text],
      child: WeatherCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                Icon(
                  nextHour.kind == PrecipitationKind.rain
                      ? Icons.water_drop
                      : Icons.ac_unit,
                  color: colors.rain,
                ),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            CustomPaint(
              size: const Size.fromHeight(44),
              painter: _Bars(
                nextHour.minutes,
                wet: colors.rain,
                dry: colors.placeholder,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Now', style: label),
                Text('${(length / 2).round()} min', style: label),
                Text('$length min', style: label),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bars extends CustomPainter {
  const _Bars(this.minutes, {required this.wet, required this.dry});

  /// The amount that fills the chart, in mm per hour. Fixed, so that drizzle
  /// never looks like a downpour.
  static const _full = 10.0;

  /// The mark for a dry minute.
  static const _least = 2.0;

  final List<double> minutes;
  final Color wet;
  final Color dry;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / minutes.length;
    for (final (i, amount) in minutes.indexed) {
      // The root keeps light rain visible next to the heaviest.
      final share = math.sqrt(amount.clamp(0, _full) / _full);
      final height = math.max(_least, size.height * share);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            i * step + step * 0.15,
            size.height - height,
            step * 0.7,
            height,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = amount > 0 ? wet : dry,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.minutes != minutes || old.wet != wet || old.dry != dry;
}
