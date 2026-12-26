import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/city.dart';
import 'package:climora/screens/weather_screen.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/widgets/weather_icon.dart';

import 'support/fake_weather.dart';
import 'support/fakes.dart';
import 'support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  bool isDark(WidgetTester tester) =>
      tester.element(find.byType(WeatherScreen)).colors == ClimoraColors.dark;

  testWidgets('it turns dark at sunset by itself, without a request', (
    tester,
  ) async {
    // The phone's own dark mode makes no difference.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    world.weather.oneCall =
        (_) => oneCallJson(current: {'weather': sky(802, '02d')});
    await tester.pumpClimora(world);
    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;
    bool? iconIsNight() =>
        tester.widget<WeatherIcon>(find.byType(WeatherIcon).first).night;
    expect(isDark(tester), isFalse);
    expect(background(), const Color(0xffe0edff));
    expect(iconIsNight(), isFalse);

    world.weather
      ..requests.clear()
      ..offline = true;
    world.now = DateTime.utc(2026, 12, 24, 15, 59);
    await tester.pump(const Duration(minutes: 1));
    expect(isDark(tester), isFalse);

    world.now = DateTime.utc(2026, 12, 24, 16);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(isDark(tester), isTrue);
    expect(background(), const Color(0xff384351));
    // Not a sun in the night sky.
    expect(iconIsNight(), isTrue);
    expect(world.weather.requests, isEmpty);

    // Opened again after sunrise.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    world.now = DateTime.utc(2026, 12, 25, 8, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(isDark(tester), isFalse);
  });

  testWidgets('it follows the city on screen, once its weather is there', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    final app = await tester.pumpClimora(world);
    expect(isDark(tester), isFalse);

    world.weather
      ..delay = const Duration(seconds: 1)
      ..oneCall = (_) => oneCallJson(timezone: 'Asia/Tokyo', offset: 32400);
    final loading = app
        .read(forecastProvider.notifier)
        .show(const City(name: 'Tokyo', lat: 35.7, lon: 139.7, country: 'JP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(isDark(tester), isFalse);
    await tester.pump(const Duration(seconds: 3));
    await loading;
    await tester.pumpAndSettle();
    expect(isDark(tester), isTrue);
  });

  testWidgets('without a place it follows the phone', (tester) async {
    world.weather.offline = true;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpClimora(world);
    expect(isDark(tester), isTrue);
    expect(world.launchThemes, [null]);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(isDark(tester), isFalse);
    expect(world.launchThemes.last, isNull);
  });

  testWidgets('the next launch screen matches the app', (tester) async {
    await tester.pumpClimora(world);
    expect(world.launchThemes.last, isFalse);

    world.now = DateTime.utc(2026, 12, 24, 16);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(world.launchThemes.last, isTrue);
  });
}
