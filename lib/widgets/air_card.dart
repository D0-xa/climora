import 'package:material_ui/material_ui.dart';

import 'package:climora/format/air_text.dart';
import 'package:climora/models/air_quality.dart';
import 'package:climora/screens/air_screen.dart';
import 'package:climora/theme/climora_colors.dart';

import 'air_scale.dart';
import 'layout.dart';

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
                  AirSummary(air, picture: AirScale(air.level)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The level in words and as a [picture], what is behind it, and what to do about
/// it.
class AirSummary extends StatelessWidget {
  const AirSummary(this.air, {required this.picture, super.key});

  final AirQuality air;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    final level = air.level;
    final small = TextStyle(fontSize: 12, color: context.colors.muted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        // Everything at once, apart from the picture, which can have buttons.
        Spoken(
          label: describeAir(air),
          child: Text(level.label, style: const TextStyle(fontSize: 24)),
        ),
        picture,
        if (describeCause(air) case final cause?)
          ExcludeSemantics(child: Text(cause)),
        ExcludeSemantics(child: Text(adviceFor(level), style: small)),
      ],
    );
  }
}
