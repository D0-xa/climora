import 'package:flutter_test/flutter_test.dart';

import 'package:climora/data/alert_parser.dart';
import 'package:climora/data/open_weather_api.dart';
import 'package:climora/models/place_clock.dart';

import '../support/fake_weather.dart';

void main() {
  const clock = PlaceClock.fixed(Duration(hours: 1));
  DateTime utc(int day, int hour, [int minute = 0, int second = 0]) =>
      DateTime.utc(2026, 12, day, hour, minute, second);

  test('alerts read the way agencies send them', () {
    final alert =
        parseAlerts([
          alertJson(
            event: 'persistent rain',
            start: utc(25, 6),
            end: utc(25, 23),
            text: ' Stay in. ',
            tags: ['Rain'],
          ),
        ], clock).single;
    expect(alert.event, 'Persistent rain');
    expect(alert.sender, 'Met Office');
    expect(alert.start, utc(25, 7));
    expect(alert.end, utc(26, 0));
    expect(alert.texts, ['Stay in.']);
    expect(alert.tags, ['Rain']);
  });

  test('one that cannot be read is skipped, and gaps are filled', () {
    final alerts = parseAlerts([
      'nonsense',
      {'event': 'No times'},
      {'event': 5, 'start': 'soon', 'end': 1},
      {
        'start': unix(utc(25, 6)),
        'end': unix(utc(25, 7)),
        'description': null,
        'tags': 'Rain',
      },
    ], clock);
    expect(alerts.single.event, 'Weather alert');
    expect(alerts.single.sender, '');
    expect(alerts.single.texts, isEmpty);
    expect(alerts.single.tags, isEmpty);

    expect(parseAlerts(null, clock), isEmpty);
    expect(parseAlerts('none', clock), isEmpty);
  });

  test('the preview is one line that says what it is about', () {
    String preview(String text) =>
        parseAlerts([
          alertJson(
            event: 'Yellow Warning',
            start: utc(25, 6),
            end: utc(25, 7),
            text: text,
          ),
        ], clock).single.preview;
    expect(preview('Heavy rain.\n\nStay  in.'), 'Heavy rain. Stay in.');
    expect(preview('* WHAT...Rip currents.\n\n* WHERE...'), startsWith('Rip'));
    expect(preview(''), '');
  });

  group('parts of one alert', () {
    Json snow(DateTime start, DateTime end, String text) =>
        alertJson(event: 'Snow', start: start, end: end, text: text);

    test('become one when they overlap or follow each other', () {
      final alert =
          parseAlerts([
            // A minute apart, as in Brazil.
            snow(utc(26, 9, 1), utc(27, 9), 'third'),
            snow(utc(25, 6), utc(26, 9), 'first'),
            snow(utc(25, 12), utc(25, 18), 'second'),
            snow(utc(25, 13), utc(25, 14), 'first'),
          ], clock).single;
      expect(alert.start, utc(25, 7));
      expect(alert.end, utc(27, 10));
      expect(alert.texts, ['first', 'second', 'third']);
    });

    test('stay apart with a break, another name or another agency', () {
      final alerts = parseAlerts([
        snow(utc(26, 9), utc(26, 12), 'later'),
        snow(utc(25, 6), utc(25, 9), 'sooner'),
        alertJson(event: 'Wind', start: utc(25, 7), end: utc(25, 9)),
        {...snow(utc(25, 8), utc(25, 9), 'sooner'), 'sender_name': 'JMA'},
      ], clock);
      expect(alerts.map((alert) => alert.event), [
        'Snow',
        'Wind',
        'Snow',
        'Snow',
      ]);
      expect(alerts.last.texts, ['later']);
    });
  });

  group('line breaks', () {
    test('at a fixed width are undone, but not paragraphs or lists', () {
      expect(
        unwrapText(
          'Heavy rainfall over the past week, combined with areas of snow melt,\n'
          'has increased soil moisture to high levels across western Washington.\n'
          '\n'
          '* WHERE...Lowlands of Western Skagit and Northwestern Snohomish\n'
          'Counties and Downtown Everett.\n'
          '* WHEN...From 4 AM to 10 AM PST Saturday.\n'
          '\n'
          'The combination of rain and snow melt will put extra pressure on\n'
          'soil instability.\n'
          '\n'
          r'$$'
          '\n',
        ),
        'Heavy rainfall over the past week, combined with areas of snow melt, '
        'has increased soil moisture to high levels across western Washington.\n'
        '\n'
        '* WHERE...Lowlands of Western Skagit and Northwestern Snohomish '
        'Counties and Downtown Everett.\n'
        '* WHEN...From 4 AM to 10 AM PST Saturday.\n'
        '\n'
        'The combination of rain and snow melt will put extra pressure on soil '
        'instability.',
      );
    });

    test('in other texts are kept', () {
      const german =
          'There is a risk of persistent rain (level 2 of 4).\n'
          'Precipitation amounts: 40-60 l/m²';
      expect(unwrapText(german), german);
      final long = '${'word ' * 40}end.\nNext line.';
      expect(unwrapText(long), long);
    });

    test('with only spaces between them count as one paragraph break', () {
      expect(unwrapText('One.\n          \n   \n###\n\nTwo.'), 'One.\n\nTwo.');
    });
  });
}
