import 'package:flutter/services.dart';

/// Makes the next launch screen dark or light, or the same as the phone if
/// [isNight] is null.
///
/// Only Android 12 and later can. Elsewhere it always follows the phone.
Future<void> setLaunchTheme(bool? isNight) async {
  try {
    await const MethodChannel(
      'climora/launch_theme',
    ).invokeMethod<void>('set', isNight);
  } on MissingPluginException {
    // Not on iOS, where the launch screen is a fixed file.
  }
}
