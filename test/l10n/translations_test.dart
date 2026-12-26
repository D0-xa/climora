import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:climora/format/names.dart';
import 'package:climora/format/weather_format.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/city.dart';
import 'package:climora/models/forecast.dart';
import 'package:climora/models/units.dart';

Map<String, String> _read(String code) => {
  for (final MapEntry(:key, :value)
      in (jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync()) as Map)
          .entries)
    if (!'$key'.startsWith('@')) '$key': '$value',
};

/// All of https://openweathermap.org/weather-conditions.
const _conditions = [
  ...[200, 201, 202, 210, 211, 212, 221, 230, 231, 232],
  ...[300, 301, 302, 310, 311, 312, 313, 314, 321],
  ...[500, 501, 502, 503, 504, 511, 520, 521, 522, 531],
  ...[600, 601, 602, 611, 612, 613, 615, 616, 620, 621, 622],
  ...[701, 711, 721, 731, 741, 751, 761, 762, 771, 781],
  ...[800, 801, 802, 803, 804],
];

void main() {
  final english = _read('en');
  final codes = [
    for (final language in AppLanguage.values)
      if (language.code case final code? when code != 'en') code,
  ];
  AppText texts(String code) => lookupAppText(Locale(code));

  test('the app has every language that can be chosen', () {
    expect(
      AppText.supportedLocales.map((locale) => locale.languageCode).toSet(),
      {'en', ...codes},
    );
  });

  // Flutter only warns about these, and shows English instead.
  test('every language has every text, with the same values in it', () {
    Set<String> values(String text) => {
      for (final match in RegExp(r'\{(\w+)[,}]').allMatches(text)) match[1]!,
    };
    for (final code in codes) {
      final translated = _read(code);
      expect(translated.keys.toSet(), english.keys.toSet(), reason: code);
      for (final MapEntry(:key, :value) in translated.entries) {
        expect(value.trim(), isNotEmpty, reason: '$code $key');
        expect(values(value), values(english[key]!), reason: '$code $key');
      }
    }
  });

  test('settings are called the same where other texts mention them', () {
    for (final code in ['en', ...codes]) {
      final text = texts(code);
      expect(text.privacyLocation, contains(text.followLocation));
      expect(text.privacyNotifications, contains(text.followLocation));
    }
  });

  test('every weather condition has a description', () {
    for (final code in ['en', ...codes]) {
      final all = {
        for (final id in _conditions)
          texts(
            code,
          ).sky(SkyCondition(id: id, description: 'missing', icon: '01d')),
      };
      expect(all, isNot(contains('missing')), reason: code);
      expect(all, hasLength(_conditions.length), reason: '$code repeats one');
    }
    // OpenWeather could add one.
    const unknown = SkyCondition(id: 999, description: 'Frogs', icon: '01d');
    expect(texts('fr').sky(unknown), 'Frogs');
  });

  test('dates and numbers are written the local way', () {
    final now = DateTime.utc(2026, 12, 24, 14, 20);
    final later = DateTime.utc(2026, 12, 30, 9);
    WeatherFormat format(String code) =>
        WeatherFormat(Units.metric, texts: texts(code));

    String day(String code, DayStyle style) =>
        format(code).day(later, style, now: now);
    expect(
      [for (final style in DayStyle.values) day('fr', style)],
      ['Mer.', 'Mer. 30 déc.', 'Mercredi 30 déc.', 'Mercredi 30 décembre'],
    );
    expect(day('de', DayStyle.short), 'Mi., 30. Dez.');
    expect(day('de', DayStyle.long), 'Mittwoch, 30. Dezember');
    expect(day('es', DayStyle.long), 'Miércoles, 30 de diciembre');
    expect(day('pt', DayStyle.long), 'Quarta-feira, 30 de dezembro');
    // In the middle of a sentence, so in lower case.
    expect(format('fr').moment(later, now: now), 'mer. 09:00');

    for (final code in codes) {
      expect(format(code).precipitation(2.54), '2,5', reason: code);
      expect(format(code).hourlyPrecipitation(0.1), '<0,25', reason: code);
      expect(format(code).pressure(1013), '1013', reason: code);
    }
    expect(format('en').pressure(1013), '1,013');
    // A space that doesn't break, before the sign.
    expect(format('de').chance(0.4), '40\u00a0%');
    expect(format('pt').chance(0.4), '40%');
  });

  test('a place has its own name in each language, if there is one', () {
    const london = City(
      name: 'London',
      lat: 51.5,
      lon: -0.12,
      names: {'fr': 'Londres'},
    );
    expect(texts('en').city(london), 'London');
    expect(texts('fr').city(london), 'Londres');
    expect(texts('de').city(london), 'London');
    // Also one that an older version saved, in English.
    const sea = City(name: 'Current location', lat: 0, lon: 0);
    expect(texts('es').city(sea), 'Ubicación actual');
  });
}
