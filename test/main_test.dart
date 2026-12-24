import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/main.dart';
import 'package:climora/screens/loading_screen.dart';
import 'package:climora/services/utilities.dart' show darkMode;

void main() {
  Future<ThemeData> pumpApp(WidgetTester tester, Brightness brightness) async {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(const MyApp());
    return Theme.of(tester.element(find.byType(LoadingScreen)));
  }

  testWidgets('uses the light theme on a light device', (tester) async {
    final theme = await pumpApp(tester, Brightness.light);

    expect(darkMode, isFalse);
    expect(theme.colorScheme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, const Color(0xff0457c5));
    expect(theme.textTheme.titleMedium!.fontSize, 32.0);
  });

  testWidgets('uses the dark theme on a dark device', (tester) async {
    final theme = await pumpApp(tester, Brightness.dark);

    expect(darkMode, isTrue);
    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, const Color(0xffdde8f3));
    expect(theme.textTheme.bodySmall!.color, Colors.white);
  });
}
