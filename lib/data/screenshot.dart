import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as jpeg;
import 'package:image_picker/image_picker.dart';

/// Lets the user pick one picture, ready to send. Null if they didn't.
///
/// The phone's own picker only hands over that picture, so this needs no
/// permission.
Future<Uint8List?> pickScreenshot() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    // Would make iOS ask for access to all photos.
    requestFullMetadata: false,
  );
  return file == null ? null : prepareScreenshot(await file.readAsBytes());
}

/// Redraws any picture as a small JPEG. Only what is visible is kept, so details
/// such as where a photo was taken are gone.
@visibleForTesting
Future<Uint8List> prepareScreenshot(Uint8List bytes) async {
  // About the size of a phone's screen. By area, so that a long scrolling
  // screenshot stays readable.
  const maxPixels = 2000000;

  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (width, height) {
      final scale = math.min(1.0, math.sqrt(maxPixels / (width * height)));
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  final picture = (await codec.getNextFrame()).image;
  codec.dispose();
  final pixels = await picture.toByteData();
  final (width, height) = (picture.width, picture.height);
  picture.dispose();

  // Takes long enough to make the screen stutter.
  return compute(
    (ByteData pixels) => jpeg.encodeJpg(
      jpeg.Image.fromBytes(
        width: width,
        height: height,
        bytes: pixels.buffer,
        numChannels: 4,
      ),
      quality: 80,
    ),
    pixels!,
  );
}
