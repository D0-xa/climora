import 'package:material_ui/material_ui.dart';

import 'package:climora/format/air_text.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/screens/air_screen.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

import 'layout.dart';
import 'reveal.dart';

/// How clean the air is now. Tapping it opens the details.
class AirCard extends StatelessWidget {
  const AirCard(this.air, {super.key});

  final AirQuality air;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.card,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    // So the whole sentence belongs to the button.
    child: MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap:
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const AirScreen()),
              ),
          child: Spoken(
            label: ['Air quality', ...describeAir(air)],
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Air quality')),
                      Icon(Icons.chevron_right, color: context.colors.muted),
                    ],
                  ),
                  AirSummary(air),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The level on its scale, what is behind it, and what to do about it.
class AirSummary extends StatelessWidget {
  const AirSummary(this.air, {super.key});

  final AirQuality air;

  @override
  Widget build(BuildContext context) {
    final level = air.level;
    final small = TextStyle(fontSize: 12, color: context.colors.muted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          '${level.number} • ${level.label}',
          style: const TextStyle(fontSize: 24),
        ),
        Row(
          spacing: 8,
          children: [
            Text('1', style: small),
            Expanded(
              child: Reveal(
                // The middle of its part of the scale.
                values: [(level.index + 0.5) / AirLevel.values.length],
                builder:
                    (context, values) => CustomPaint(
                      size: const Size.fromHeight(18),
                      painter: _Scale(
                        values.single,
                        marker: context.colors.heading,
                        ring: context.colors.card,
                      ),
                    ),
              ),
            ),
            Text('${AirLevel.values.length}', style: small),
          ],
        ),
        if (describeCause(air) case final cause?) Text(cause),
        Text(adviceFor(level), style: small),
      ],
    );
  }
}

/// One coloured part for each level, and a marker on it.
class _Scale extends CustomPainter {
  const _Scale(this.position, {required this.marker, required this.ring});

  static const _thickness = 8.0;
  static const _gap = 3.0;

  /// From 0 to 1.
  final double position;
  final Color marker;

  /// Around the marker, so it stands out on every colour.
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final width = size.width / AirLevel.values.length;
    for (final level in AirLevel.values) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            level.index * width + _gap / 2,
            middle - _thickness / 2,
            width - _gap,
            _thickness,
          ),
          const Radius.circular(_thickness / 2),
        ),
        Paint()..color = airColor(level),
      );
    }
    final center = Offset(position * size.width, middle);
    canvas
      ..drawCircle(center, middle, Paint()..color = ring)
      ..drawCircle(center, middle - 2.5, Paint()..color = marker);
  }

  @override
  bool shouldRepaint(_Scale old) =>
      old.position != position || old.marker != marker || old.ring != ring;
}
