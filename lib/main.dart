import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'package:climora/data/settings_store.dart';
import 'package:climora/models/units.dart';
import 'package:climora/screens/weather_screen.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/app_theme.dart';
import 'package:climora/widgets/status_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) Hive.init((await getApplicationDocumentsDirectory()).path);
  final box = await Hive.openBox<dynamic>(SettingsStore.boxName);
  await dotenv.load();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Roboto'], text);
  });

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

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Climora',
    theme: lightTheme,
    darkTheme: darkTheme,
    themeMode: switch (ref.watch(themeProvider)) {
      ThemeChoice.device => ThemeMode.system,
      ThemeChoice.light => ThemeMode.light,
      ThemeChoice.dark => ThemeMode.dark,
    },
    builder: (context, child) => StatusBarStyle(child: child!),
    home: const WeatherScreen(),
  );
}
