import 'package:flutter_test/flutter_test.dart';

import 'package:climora/format/links.dart';

void main() {
  /// The links in [text], as shown and as opened.
  Map<String, String> links(String text) {
    final parts = splitLinks(text);
    // Nothing is ever lost or changed.
    expect(parts.map((part) => part.text).join(), text);
    return {
      for (final (:text, :link) in parts)
        if (link != null) text: '$link',
    };
  }

  test('finds the links in real alerts', () {
    expect(
      links(
        'visit www.weather.gov/seattle, select Hydrology\n'
        'hazards at: http://bit.ly/2mtA3wn',
      ),
      {
        'www.weather.gov/seattle': 'https://www.weather.gov/seattle',
        'http://bit.ly/2mtA3wn': 'http://bit.ly/2mtA3wn',
      },
    );
    expect(links('send an email to NLstorm@ec.gc.ca or post #NLwx.'), {
      'NLstorm@ec.gc.ca': 'mailto:NLstorm@ec.gc.ca',
    });
  });

  test('leaves out the punctuation around them', () {
    for (final text in [
      'See https://a.org/b.',
      '(https://a.org/b).',
      '"https://a.org/b"',
      'https://a.org/b, and more',
      'https://a.org/bをご覧ください',
    ]) {
      expect(links(text).keys, ['https://a.org/b'], reason: text);
    }
    expect(links('https://a.org/b_(c)').keys, ['https://a.org/b_(c)']);
    expect(links('Write to me@a.org.').keys, ['me@a.org']);
  });

  test('leaves ordinary text alone', () {
    for (final text in [
      '',
      'Rain at 5 PM.Stay in. Call 555-0100.',
      'Gombe.Other states, weather.gov',
      'www. or https://... or https://localhost',
      'Gusts @ 90 km/h',
    ]) {
      expect(links(text), isEmpty, reason: text);
    }
  });
}
