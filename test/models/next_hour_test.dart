import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/next_hour.dart';

void main() {
  final texts = lookupAppText(const Locale('en'));

  /// Runs of the same amount, as (minutes, mm per hour).
  String? describe(
    List<(int, double)> runs, {
    PrecipitationKind kind = PrecipitationKind.rain,
  }) {
    final next = NextHour.of([
      for (final (length, amount) in runs) ...List.filled(length, amount),
    ], kind);
    return next == null ? null : texts.nextHour(next);
  }

  test('says when it starts and stops', () {
    expect(describe([(32, 0), (28, 1.5)]), 'Light rain starting in 32 min');
    expect(describe([(12, 9), (48, 0)]), 'Heavy rain stopping in 12 min');
    expect(
      describe([(6, 0.4), (46, 0), (8, 0.1)]),
      'Light rain stopping in 6 min, back in 52 min',
    );
    expect(
      describe([(30, 1), (30, 4)]),
      'Moderate rain for at least the next hour',
    );
  });

  test('knows less as the forecast gets older', () {
    expect(describe([(40, 1)]), 'Light rain for at least the next 40 min');
    expect(describe([(10, 1)]), 'Light rain for at least the next 10 min');
    expect(describe([(9, 1)]), isNull);
    expect(describe([]), isNull);
  });

  test('has nothing to say when it stays dry', () {
    expect(describe([(60, 0)]), isNull);
    expect(describe([(60, 0.05)]), isNull);
  });

  test('a pause under 5 minutes is not the end', () {
    expect(
      describe([(10, 1), (4, 0), (6, 1), (40, 0)]),
      'Light rain stopping in 20 min',
    );
    expect(
      describe([(10, 1), (5, 0), (45, 1)]),
      'Light rain stopping in 10 min, back in 15 min',
    );
    expect(
      describe([(10, 1), (4, 0), (46, 1)]),
      'Light rain for at least the next hour',
    );
    expect(describe([(58, 1), (2, 0)]), 'Light rain stopping in 58 min');
  });

  test('the strength is that of the coming spell, not a later one', () {
    expect(
      describe([(5, 1), (20, 0), (35, 9)]),
      'Light rain stopping in 5 min, back in 25 min',
    );
  });

  test('snow is called snow', () {
    expect(
      describe([(60, 1.8)], kind: PrecipitationKind.snow),
      'Light snow for at least the next hour',
    );
    expect(
      describe([(5, 0), (55, 3)], kind: PrecipitationKind.both),
      'Moderate rain and snow starting in 5 min',
    );
  });
}
