import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/app_theme.dart';
import 'package:climora/widgets/moon.dart';
import 'package:climora/widgets/weather_icon.dart';

import '../support/pump_app.dart';

void main() {
  Future<IconMoonPainter?> moon(
    WidgetTester tester,
    String code, {
    ThemeData? theme,
    bool? night,
  }) async {
    await tester.pumpWidget(
      Theme(
        data: theme ?? darkTheme,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: WeatherIcon(code, size: 45, night: night, key: UniqueKey()),
          ),
        ),
      ),
    );
    await tester.loadImages();
    return tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.foregroundPainter)
        .whereType<IconMoonPainter>()
        .firstOrNull;
  }

  testWidgets('only icons with a moon have craters', (tester) async {
    for (final code in ['01n', '02n', '10n']) {
      expect((await moon(tester, code))?.icon, code);
    }
    for (final code in ['01d', '02d', '04n', '11n', '13n']) {
      expect(await moon(tester, code), isNull, reason: code);
    }
    expect((await moon(tester, '01d', night: true))?.icon, '01n');
    expect(await moon(tester, '01n', night: false), isNull);
  });

  testWidgets('the craters match the colour of the moon', (tester) async {
    final onDark = (await moon(tester, '01n'))!.color;
    final onLight = (await moon(tester, '01n', theme: lightTheme))!.color;
    expect(onDark.computeLuminance(), greaterThan(0.6));
    expect(onLight.computeLuminance(), lessThan(0.1));
  });
}
