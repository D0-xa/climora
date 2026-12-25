import 'package:flutter_test/flutter_test.dart';

import 'package:climora/theme/weather_art.dart';

void main() {
  test('UV levels start where the World Health Organization says', () {
    expect(
      [0.0, 2.4, 2.5, 5.0, 6.0, 7.0, 8.0, 10.0, 11.0, 14.0].map(UvLevel.of),
      [
        UvLevel.low,
        UvLevel.low,
        UvLevel.moderate,
        UvLevel.moderate,
        UvLevel.high,
        UvLevel.high,
        UvLevel.veryHigh,
        UvLevel.veryHigh,
        UvLevel.extreme,
        UvLevel.extreme,
      ],
    );
  });
}
