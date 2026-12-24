import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'package:climora/data/settings_store.dart';
import 'package:climora/screens/weather_screen.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
    ),
  );
  if (!kIsWeb) Hive.init((await getApplicationDocumentsDirectory()).path);
  final box = await Hive.openBox<dynamic>(SettingsStore.boxName);
  await dotenv.load();

  runApp(
    ProviderScope(
      overrides: [settingsStoreProvider.overrideWithValue(SettingsStore(box))],
      // Riverpod retries failed providers by default. Each retry counts towards
      // the API quota, so failures are shown and the user decides.
      retry: (_, _) => null,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Climora',
    theme: lightTheme,
    darkTheme: darkTheme,
    home: const WeatherScreen(),
  );
}
