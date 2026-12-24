import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/screens/weather_screen.dart';
import 'package:climora/theme/climora_colors.dart';

import 'support/fakes.dart';
import 'support/pump_app.dart';

void main() {
  testWidgets('follows the device between light and dark while open', (
    tester,
  ) async {
    final world = await FakeWorld.create();
    addTearDown(world.close);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpClimora(world);

    BuildContext context() => tester.element(find.byType(WeatherScreen));
    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;

    expect(context().colors, ClimoraColors.light);
    expect(background(), const Color(0xffe0edff));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(context().colors, ClimoraColors.dark);
    expect(background(), const Color(0xff384351));
  });
}
