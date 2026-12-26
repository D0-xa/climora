import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/models/units.dart';
import 'package:climora/widgets/air_card.dart';
import 'package:climora/widgets/alert_card.dart';
import 'package:climora/widgets/condition_cards.dart';
import 'package:climora/widgets/day_forecast.dart';
import 'package:climora/widgets/hour_details.dart';
import 'package:climora/widgets/loading_weather.dart';

import '../support/fake_weather.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

const _sizes = [
  Size(320, 640),
  Size(360, 740),
  Size(411, 891),
  Size(600, 960),
  Size(840, 1100),
  // A phone on its side.
  Size(891, 411),
  Size(1280, 800),
];
const _textScales = [0.8, 1.0, 1.3, 2.0];

void main() {
  setUpAll(loadRealFonts);

  late FakeWorld world;

  setUp(() async {
    world = await FakeWorld.create();
    // The longest text and widest numbers the cards are likely to get.
    final sky_ = sky(522, '09d', 'heavy intensity shower rain');
    final json = {'weather': sky_, 'wind_speed': 30, 'wind_deg': 50};
    world.weather
      ..reverse = ((_) => [
        placeJson(
          'Municipal Area Council',
          state: 'Federal Capital Territory',
          country: 'NG',
        ),
      ])
      ..oneCall = (_) => oneCallJson(
        // The longest sentence, with both rain and snow.
        minutes: [
          for (var i = 0; i < 60; i++) i < 11 || i > 50 ? 5 : 0,
        ],
        alerts: [
          for (final (i, event) in [
            'Moderate thunderstorm and flash flooding warning',
            'Unwetterwarnungsaktualisierungsmeldung',
          ].indexed)
            alertJson(
              event: event,
              start: testNow.add(Duration(days: 7 * i)),
              end: testNow.add(Duration(days: 7 + 7 * i)),
              text: 'Rivers are high and still rising. ' * 40,
              tags: ['Flood'],
            ),
        ],
        current: {
          ...json,
          'rain': {'1h': 5},
          'snow': {'1h': 5},
          'temp': -18.4,
          'uvi': 11,
        },
        hour: {
          ...json,
          'rain': {'1h': 12.5},
        },
        day: {
          ...json,
          'rain': 88.4,
          'temp': {'max': -11, 'min': -28},
          'summary': 'Expect a day of partly cloudy with rain',
        },
      );
  });

  tearDown(() => world.close());

  /// Overflowing throws, so taking the exception is the check.
  Future<void> expectFits(
    WidgetTester tester,
    String screen, {
    bool settles = true,
  }) async {
    for (final size in _sizes) {
      for (final scale in _textScales) {
        tester.resize(size, textScale: scale);
        settles ? await tester.pumpAndSettle() : await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: '$screen at $size with $scale text',
        );
      }
    }
  }

  testWidgets('the main screen fits every size', (tester) async {
    await tester.pumpClimora(world);
    expect(
      find.text(
        'Moderate rain and snow stopping in 11 min, back in 51 min',
      ),
      findsOneWidget,
    );
    await tester.loadImages();
    await expectFits(tester, 'main');
  });

  testWidgets('the loading shapes fit every size', (tester) async {
    world.weather.delay = const Duration(seconds: 5);
    await tester.pumpClimora(world, settle: false);
    expect(find.byType(LoadingWeather), findsOneWidget);
    await expectFits(tester, 'loading', settles: false);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a long city name shrinks to fit the search bar', (
    tester,
  ) async {
    const long = 'Municipal Area Council';
    double shown() =>
        tester.widget<EditableText>(find.byType(EditableText)).style.fontSize!;
    // Only in the bar, never repeated below it.
    final names = find.text(long);

    await tester.pumpClimora(world, size: const Size(600, 960));
    expect(shown(), 20);
    expect(names, findsOneWidget);

    tester.resize(const Size(360, 740));
    await tester.pumpAndSettle();
    expect(shown(), inExclusiveRange(15, 20));
    expect(names, findsOneWidget);
    // All of it can be seen without scrolling the text field.
    final field = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(EditableText),
        matching: find.byType(Scrollable),
      ),
    );
    expect(field.position.maxScrollExtent, 0);

    tester.resize(const Size(320, 640), textScale: 2);
    await tester.pumpAndSettle();
    expect(shown(), 15);
    expect(names, findsOneWidget);
  });

  testWidgets('the first launch fits every size', (tester) async {
    world.location.fail(LocationProblem.permissionNeeded);
    await tester.pumpClimora(world);
    await tester.loadImages();
    expect(find.text('Use my location'), findsOneWidget);
    await expectFits(tester, 'first launch');
  });

  testWidgets('12-hour time and the widest units fit every size', (
    tester,
  ) async {
    await world.store.saveUnits(
      const Units(
        temperature: TemperatureUnit.fahrenheit,
        pressure: PressureUnit.mmHg,
        precipitation: PrecipitationUnit.inches,
      ),
    );
    await tester.pumpClimora(world, twentyFourHour: false);
    await tester.loadImages();
    expect(find.textContaining(' PM'), findsWidgets);
    await expectFits(tester, 'main');
  });

  testWidgets('the settings fit every size', (tester) async {
    await tester.pumpClimora(world);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await expectFits(tester, 'settings');

    for (final page in ['Send feedback', 'Privacy']) {
      tester.resize(const Size(411, 891));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(page));
      await tester.tap(find.text(page));
      await tester.pumpAndSettle();
      await expectFits(tester, page);
      if (page == 'Send feedback') {
        tester.resize(const Size(411, 891));
        await tester.pumpAndSettle();
        world.screenshot = () async => testPicture;
        await tester.tap(find.text('Wrong weather'));
        await tester.ensureVisible(find.text('Add a screenshot'));
        await tester.tap(find.text('Add a screenshot'));
        await tester.pumpAndSettle();
        await expectFits(tester, '$page with a screenshot');
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the alerts fit every size', (tester) async {
    await tester.pumpClimora(world, twentyFourHour: false);
    await tester.tap(find.byType(AlertCard));
    await tester.pumpAndSettle();
    expect(find.text('Issued by Met Office'), findsNWidgets(2));
    await expectFits(tester, 'alerts');
  });

  testWidgets('the air quality fits every size', (tester) async {
    world.weather.air =
        (_) => airJson(level: 5, amounts: [999, 1999, 999, 999, 999, 99999]);
    await tester.pumpClimora(world, twentyFourHour: false);
    await tester.loadImages();
    await expectFits(tester, 'main with air quality');
    tester.resize(const Size(411, 891));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(AirCard));
    await tester.tap(find.byType(AirCard));
    await tester.pumpAndSettle();
    expect(find.text('Next 24 hours'), findsOneWidget);
    await expectFits(tester, 'air quality');
  });

  testWidgets('a day fits every size', (tester) async {
    await tester.pumpClimora(world);
    await tester.ensureVisible(find.text('Friday 25 Dec'));
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    await tester.loadImages();
    await expectFits(tester, 'day');
  });

  testWidgets('phones get two columns of cards, or one for large text', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    bool sideBySide() =>
        tester.getTopLeft(find.byType(WindCard)).dy ==
        tester.getTopLeft(find.byType(HumidityCard)).dy;

    expect(sideBySide(), isTrue);
    tester.resize(const Size(320, 640));
    await tester.pumpAndSettle();
    expect(sideBySide(), isTrue);
    tester.resize(const Size(360, 740), textScale: 2);
    await tester.pumpAndSettle();
    expect(sideBySide(), isFalse);
  });

  testWidgets('small text does not squeeze the hours together', (tester) async {
    await tester.pumpClimora(world, textScale: 0.8);
    final wind = find.widgetWithText(OutlinedButton, 'Wind');
    await tester.ensureVisible(wind);
    await tester.tap(wind);
    await tester.pumpAndSettle();
    await tester.loadImages();
    final arrows = find.descendant(
      of: find.byType(HourDetails),
      matching: find.byType(Image),
    );
    // Between centres, because the arrows are turned.
    final spacing =
        tester.getCenter(arrows.at(1)).dx - tester.getCenter(arrows.at(0)).dx;
    expect(spacing - tester.getSize(arrows.first).width, greaterThan(8));
  });

  testWidgets('daily icons sit two thirds across, and make way for text', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    await tester.loadImages();

    // How far across the card each icon is, from 0 to 1.
    List<double> positions() => [
      for (final icon
          in find
              .descendant(
                of: find.byType(DayForecast),
                matching: find.byType(Image),
              )
              .evaluate())
        (tester.getCenter(find.byWidget(icon.widget)).dx -
                tester.getTopLeft(find.byType(DayForecast)).dx) /
            tester.getSize(find.byType(DayForecast)).width,
    ];

    tester.resize(const Size(411, 891), textScale: 0.8);
    await tester.pumpAndSettle();
    expect(positions(), everyElement(closeTo(2 / 3, 0.005)));

    tester.resize(const Size(360, 740), textScale: 1.3);
    await tester.pumpAndSettle();
    expect(positions(), everyElement(lessThan(0.66)));
    expect(positions().toSet(), hasLength(1));
  });

  testWidgets('on its side, day tabs fill the width and get shorter', (
    tester,
  ) async {
    world.weather.oneCall = (_) => oneCallJson();
    await tester.pumpClimora(world);
    await tester.tap(find.text('Friday 25 Dec'));
    await tester.pumpAndSettle();
    final tabs = find.byType(Tab);
    final upright = tester.getSize(tabs.first).height;
    expect(
      tester.getCenter(find.text('Fri')).dx,
      closeTo(tester.getCenter(tabs.at(1)).dx, 1),
    );

    tester.resize(const Size(891, 411));
    await tester.pumpAndSettle();
    expect(tester.getSize(tabs.first).height, lessThan(upright - 15));
    expect(tester.getTopRight(tabs.last).dx, closeTo(891 - 15, 1));
    // The day has moved left, to make room for the temperatures.
    expect(
      tester.getCenter(find.text('Fri')).dx,
      lessThan(tester.getCenter(tabs.at(1)).dx - 10),
    );
  });

  testWidgets('wide screens put the details beside the forecast', (
    tester,
  ) async {
    await tester.pumpClimora(world, size: const Size(1280, 800));
    expect(tester.getTopLeft(find.byType(HourDetails)).dx, greaterThan(640));
  });
}
