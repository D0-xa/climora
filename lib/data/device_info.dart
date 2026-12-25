import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

typedef AppInfo = ({String version, String system});

/// The app's version, and what it runs on.
Future<AppInfo> readAppInfo() async {
  final app = await PackageInfo.fromPlatform();
  final device = DeviceInfoPlugin();
  final system = switch (Platform.operatingSystem) {
    'android' => 'Android ${(await device.androidInfo).version.release}',
    'ios' => 'iOS ${(await device.iosInfo).systemVersion}',
    final other => other,
  };
  return (version: '${app.version} (${app.buildNumber})', system: system);
}
