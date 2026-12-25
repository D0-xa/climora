import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/air_quality.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/theme/weather_art.dart';

/// From the colours themselves, because `textContrastGuideline` guesses them
/// from the pixels and is misled by pictures and thin text.
double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return math.max(x, y) / math.min(x, y);
}

void main() {
  for (final (name, dark, c) in [
    ('light', false, ClimoraColors.light),
    ('dark', true, ClimoraColors.dark),
  ]) {
    test('$name text stands out enough to read', () {
      final skies = [
        for (final id in [200, 300, 500, 600, 700, 800, 803])
          skyColor(id, dark: dark),
      ];
      final failures = [
        for (final (what, text, backgrounds) in [
          ('heading', c.heading, [c.card, ...skies]),
          ('muted', c.muted, [c.card, c.dialog, c.loadingBackground, ...skies]),
          ('rain', c.rain, [c.card]),
          ('summary', c.summary, skies),
          ('chip', c.chipText, [c.chip, c.card]),
          ('alert', c.onAlert, [c.alert]),
          ('link', c.link, [c.dialogTile]),
          ('air', onAirColor, AirLevel.values.map(airColor).toList()),
          ('button', c.onAccent, [c.accent, c.link]),
        ])
          for (final background in backgrounds)
            if (_contrast(text, background) < 4.5)
              '$what on $background: '
                  '${_contrast(text, background).toStringAsFixed(2)}',
      ];
      expect(failures, isEmpty);
    });
  }
}
