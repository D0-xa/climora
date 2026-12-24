import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:climora/main.dart';

import 'fakes.dart';

extension PumpApp on WidgetTester {
  /// Starts the real app against [world], and waits for the first forecast.
  Future<ProviderContainer> pumpClimora(
    FakeWorld world, {
    Size size = const Size(411, 891),
    double textScale = 1,
  }) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    resize(size, textScale: textScale);
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearAllTestValues);

    await pumpWidget(
      ProviderScope(
        overrides: world.overrides,
        retry: (_, _) => null,
        child: const MyApp(),
      ),
    );
    await pumpAndSettle();
    return ProviderScope.containerOf(element(find.byType(MyApp)));
  }

  void resize(Size size, {double textScale = 1}) {
    view.devicePixelRatio = 1;
    view.physicalSize = size;
    platformDispatcher.textScaleFactorTestValue = textScale;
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
  final root =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final fonts = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());

  // google_fonts registers each weight as a family of its own.
  const families = {
    'Roboto': 'Roboto-Regular.ttf',
    'Roboto_regular': 'Roboto-Regular.ttf',
    'Roboto_500': 'Roboto-Medium.ttf',
    'MaterialIcons': 'MaterialIcons-Regular.otf',
  };
  for (final MapEntry(key: family, value: file) in families.entries) {
    await (FontLoader(family)..addFont(read(file))).load();
  }
}
