import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/main.dart';

import 'fakes.dart';

extension PumpApp on WidgetTester {
  /// Starts the real app against [world], and waits for the first forecast
  /// unless told not to [settle].
  Future<ProviderContainer> pumpClimora(
    FakeWorld world, {
    Size size = const Size(411, 891),
    double textScale = 1,
    bool twentyFourHour = true,
    bool settle = true,
  }) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    resize(size, textScale: textScale);
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearAllTestValues);
    platformDispatcher.alwaysUse24HourFormatTestValue = twentyFourHour;

    await pumpWidget(
      ProviderScope(
        overrides: world.overrides,
        retry: (_, _) => null,
        child: const MyApp(),
      ),
    );
    // Anything that moves for as long as it is shown never settles.
    settle ? await pumpAndSettle() : await pump();
    return ProviderScope.containerOf(element(find.byType(MyApp)));
  }

  void resize(Size size, {double textScale = 1}) {
    view.devicePixelRatio = 1;
    view.physicalSize = size;
    platformDispatcher.textScaleFactorTestValue = textScale;
  }

  /// Opens the settings, and picks [option] in the row called [setting].
  Future<void> choose(String setting, String option) async {
    await tap(find.byTooltip('Settings'));
    await pumpAndSettle();
    await ensureVisible(find.text(setting));
    await tap(find.text(setting));
    await pumpAndSettle();
    await tap(find.text(option).last);
    await pumpAndSettle();
    await goBack();
  }

  /// Like `pageBack`, which only knows the button in English.
  Future<void> goBack() async {
    await tap(find.byType(BackButton));
    await pumpAndSettle();
  }

  /// Images only take up space once decoded, which needs real time.
  Future<void> loadImages() async {
    await runAsync(() async {
      for (final element in find.byType(Image).evaluate().toList()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await pumpAndSettle();
  }
}

/// Replaces the test font, whose square letters are far wider than Roboto's and
/// would overflow where the real app does not.
Future<void> loadRealFonts() async {
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());

  await (FontLoader('Roboto')
        ..addFont(read('assets/fonts/Roboto-Regular.ttf'))
        ..addFont(read('assets/fonts/Roboto-Medium.ttf'))
        ..addFont(read('assets/fonts/Roboto-Bold.ttf')))
      .load();

  final root =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  await (FontLoader('MaterialIcons')..addFont(
    read('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  )).load();
}
