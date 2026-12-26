import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

import 'package:climora/data/screenshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a photo loses its hidden details, but not which way is up', () async {
    // Lying on its side, red on the left: held upright, red is at the top.
    final photo = Image(width: 40, height: 20);
    fill(photo, color: ColorRgb8(0, 0, 255));
    fillRect(photo, x1: 0, y1: 0, x2: 19, y2: 19, color: ColorRgb8(255, 0, 0));
    photo.exif.imageIfd
      ..orientation = 6
      ..make = 'SecretCamera';
    photo.exif.gpsIfd.gpsLatitude = 6.5;
    final original = encodeJpg(photo, quality: 100);
    expect(latin1.decode(original), contains('SecretCamera'));

    final sent = await prepareScreenshot(original);
    expect(latin1.decode(sent), isNot(contains('SecretCamera')));
    expect(latin1.decode(sent), isNot(contains('Exif')));
    final seen = decodeJpg(sent)!;
    expect((seen.width, seen.height), (20, 40));
    expect(seen.getPixel(10, 5).r, greaterThan(200));
    expect(seen.getPixel(10, 35).b, greaterThan(200));
  });

  test('a big picture gets smaller, and keeps its shape', () async {
    final sent = await prepareScreenshot(
      encodePng(Image(width: 1080, height: 8000)),
    );
    final seen = decodeJpg(sent)!;
    expect(seen.width * seen.height, lessThan(2010000));
    expect(seen.height / seen.width, closeTo(8000 / 1080, 0.05));
  });

  test('a small one keeps its size, and a broken one fails', () async {
    final seen = decodeJpg(await prepareScreenshot(testPng(30, 50)))!;
    expect((seen.width, seen.height), (30, 50));
    await expectLater(
      prepareScreenshot(Uint8List.fromList([1, 2, 3])),
      throwsException,
    );
  });
}

Uint8List testPng(int width, int height) =>
    encodePng(Image(width: width, height: height));
