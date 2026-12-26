import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:workmanager/workmanager.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/notifications.dart';
import 'package:climora/data/open_weather_api.dart';
import 'package:climora/data/watch_files.dart';
import 'package:climora/l10n/l10n.dart';

import 'weather_check.dart';

const _task = 'weather-check';

/// Has Android run the check about every 30 minutes, also after a restart, or
/// stops it.
Future<void> scheduleChecks({required bool on}) async {
  final work = Workmanager();
  if (!on) return work.cancelByUniqueName(_task);

  await work.initialize(runInBackground);
  await work.registerPeriodicTask(
    _task,
    _task,
    frequency: const Duration(minutes: 30),
    constraints: Constraints(networkType: NetworkType.connected),
    // Keeps the timing of what is already planned.
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

/// Where Android starts, without the app itself. It can run at the same time as
/// the app, so it must not open the app's storage.
@pragma('vm:entry-point')
void runInBackground() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    final client = http.Client();
    try {
      await dotenv.load();
      await loadDates();
      await WeatherCheck(
        api: OpenWeatherApi(
          proxy: Uri.parse(dotenv.env['PROXY_URL']!),
          client: client,
        ),
        files: const WatchFiles(),
        location: const DeviceLocation(),
        notifications: Notifications(),
        now: DateTime.now,
      ).run();
    } on Object catch (e) {
      debugPrint('Background check failed: ${e.runtimeType}');
    } finally {
      client.close();
    }
    // Never "failed", which would make Android try again sooner.
    return true;
  });
}
