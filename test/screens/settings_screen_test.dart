import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/units.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

void main() {
  late FakeWorld world;

  setUp(() async => world = await FakeWorld.create());
  tearDown(() => world.close());

  Future<void> open(WidgetTester tester, [String? page]) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    if (page == null) return;
    await tester.ensureVisible(find.text(page));
    await tester.tap(find.text(page));
    await tester.pumpAndSettle();
  }

  testWidgets('the icons sit equally far from the ends of the search bar', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    final bar = tester.getRect(find.byType(SearchBar));
    final pin = tester.getRect(find.byIcon(Icons.location_on_outlined));
    final gear = tester.getRect(find.byIcon(Icons.settings_outlined));
    expect(bar.right - gear.right, pin.left - bar.left);
    expect(
      tester
          .getSize(find.widgetWithIcon(IconButton, Icons.settings_outlined))
          .shortestSide,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('a card with a short text is as wide as the others', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    await open(tester, 'Privacy');
    Rect card(String text) => tester.getRect(
      find.ancestor(
        of: find.textContaining(text),
        matching: find.byType(Material),
      ).first,
    );

    final short = card('no accounts');
    final long = card('If you allow it');
    expect(short.width, 411 - 2 * 16);
    expect((short.left, short.right), (long.left, long.right));
    expect(
      tester.getTopLeft(find.textContaining('no accounts')).dx,
      tester.getTopLeft(find.textContaining('If you allow it')).dx,
    );
  });

  testWidgets('each unit changes on its own, without a request', (
    tester,
  ) async {
    await tester.pumpClimora(world);
    world.weather.requests.clear();
    expect(find.text('18 km/h', findRichText: true), findsOneWidget);

    await tester.choose('Wind', 'Knots (kn)');
    expect(find.text('10 kn', findRichText: true), findsOneWidget);
    expect(find.text('High: 20° • Low: 5°'), findsOneWidget);
    expect(world.store.units, const Units(wind: WindUnit.knots));
    expect(world.weather.requests, isEmpty);
  });

  testWidgets('time follows the phone until chosen', (tester) async {
    await tester.pumpClimora(world, twentyFourHour: false);
    expect(find.text('4 PM'), findsWidgets);

    // Changed in the phone's settings, while the app is in the background.
    tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
    [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();
    expect(find.text('16:00'), findsWidgets);

    await tester.choose('Time', '12-hour (2:00 PM)');
    expect(find.text('4 PM'), findsWidgets);
    expect(find.text('16:00'), findsNothing);
  });

  testWidgets('the credit links to OpenWeather', (tester) async {
    await tester.pumpClimora(world);
    final credit = find.text('Weather data provided by OpenWeather');
    await tester.ensureVisible(credit);
    await tester.tap(credit);
    expect(world.links, [Uri.parse('https://openweathermap.org')]);
  });

  group('feedback', () {
    final send = find.widgetWithText(ElevatedButton, 'Send');

    Future<void> write(WidgetTester tester, String text, String email) async {
      await tester.enterText(find.byType(TextFormField).first, text);
      await tester.enterText(find.byType(TextFormField).last, email);
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();
    }

    testWidgets('is checked, sent and thanked for', (tester) async {
      await tester.pumpClimora(world);
      await open(tester, 'Send feedback');
      expect(
        find.text('Sent with it: Climora 1.2.3 (4), Android 17'),
        findsOneWidget,
      );

      await write(tester, '  ', 'nope');
      expect(find.text('Write a message first'), findsOneWidget);
      expect(find.text('Check this address, or leave it empty'), findsOneWidget);
      expect(world.feedback, isEmpty);

      await tester.tap(find.text('Idea'));
      await write(tester, ' More snow ', '');
      expect(jsonDecode(world.feedback.single.body), {
        'kind': 'Idea',
        'message': 'More snow',
        'email': '',
        'about': 'Climora 1.2.3 (4), Android 17',
      });
      expect(find.textContaining('Thank you'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('keeps the text when it cannot be sent', (tester) async {
      world.feedbackAnswer = () => throw http.ClientException('No route');
      await tester.pumpClimora(world);
      await open(tester, 'Send feedback');
      await write(tester, 'More snow', '');
      expect(find.textContaining('Check your connection'), findsOneWidget);
      expect(find.text('More snow'), findsOneWidget);

      world.feedbackAnswer = () => http.Response('{"ok":true}', 200);
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.textContaining('Thank you'), findsOneWidget);
    });

    testWidgets('can have a screenshot, until it is removed', (tester) async {
      final add = find.text('Add a screenshot');
      final picture = find.bySemanticsLabel('Your screenshot');
      await tester.pumpClimora(world);
      await open(tester, 'Send feedback');

      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(add, findsOneWidget);

      world.screenshot = () async => throw Exception('Not a picture');
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text("Couldn't open that picture"), findsOneWidget);

      world.screenshot = () async => testPicture;
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(picture, findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(picture, findsNothing);

      await tester.tap(add);
      await tester.pumpAndSettle();
      await write(tester, 'Look', '');
      expect(
        jsonDecode(world.feedback.single.body),
        containsPair('screenshot', base64Encode(testPicture)),
      );
    });

    testWidgets('asks which city has the wrong weather', (tester) async {
      await tester.pumpClimora(world);
      await open(tester, 'Send feedback');
      expect(find.textContaining('Say which city'), findsNothing);
      await tester.tap(find.text('Wrong weather'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Say which city'), findsOneWidget);
    });
  });
}
