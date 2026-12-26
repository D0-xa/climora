import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'package:climora/background/background.dart';
import 'package:climora/data/device_info.dart';
import 'package:climora/data/device_location.dart';
import 'package:climora/data/feedback_api.dart';
import 'package:climora/data/launch_theme.dart';
import 'package:climora/data/notifications.dart';
import 'package:climora/data/open_weather_api.dart';
import 'package:climora/data/screenshot.dart';
import 'package:climora/data/settings_store.dart';
import 'package:climora/data/watch_files.dart';
import 'package:climora/data/weather_repository.dart';

// Everything that reaches outside the app. Tests override these.

/// Set in `main`, because the Hive box has to be opened first.
final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => throw UnimplementedError('Override settingsStoreProvider'),
);

final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final deviceLocationProvider = Provider((ref) => const DeviceLocation());

/// Where all requests go. See `tools/proxy`.
final proxyProvider = Provider((ref) {
  final address = dotenv.env['PROXY_URL'] ?? '';
  if (address.isEmpty) throw StateError('Add PROXY_URL to .env');
  return Uri.parse(address);
});

final openWeatherApiProvider = Provider((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return OpenWeatherApi(proxy: ref.watch(proxyProvider), client: client);
});

final feedbackApiProvider = Provider((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return FeedbackApi(proxy: ref.watch(proxyProvider), client: client);
});

final pickScreenshotProvider = Provider((ref) => pickScreenshot);

final appInfoProvider = FutureProvider((ref) => readAppInfo());

/// Has the next launch screen match the app.
final launchThemeProvider = Provider((ref) => setLaunchTheme);

final notificationsProvider = Provider((ref) => Notifications());

final watchFilesProvider = Provider((ref) => const WatchFiles());

final scheduleChecksProvider = Provider((ref) => scheduleChecks);

/// Opens a web page in the browser, or an address in the email app. False if the
/// phone has no app for it.
final openLinkProvider = Provider<Future<bool> Function(Uri)>(
  (ref) => (link) async {
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  },
);

final weatherRepositoryProvider = Provider(
  (ref) => WeatherRepository(
    ref.watch(openWeatherApiProvider),
    store: ref.watch(settingsStoreProvider),
    now: ref.watch(nowProvider),
  ),
);
