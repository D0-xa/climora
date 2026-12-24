import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all text uses the bundled font', () {
    for (final theme in [lightTheme, darkTheme]) {
      final text = theme.textTheme;
      for (final style in [
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
        text.headlineMedium,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(style!.fontFamily, 'Roboto');
      }
    }
  });

  test('the font and its licence ship with the app', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final roboto = manifest.cast<Map<String, dynamic>>().singleWhere(
      (font) => font['family'] == 'Roboto',
    );
    final files = [
      for (final font in roboto['fonts'] as List)
        (font as Map<String, dynamic>)['asset'] as String,
    ];
    expect(files, hasLength(2));
    for (final file in files) {
      expect((await rootBundle.load(file)).lengthInBytes, greaterThan(50000));
    }
    expect(
      await rootBundle.loadString('assets/fonts/OFL.txt'),
      contains('SIL Open Font License'),
    );
  });
}
