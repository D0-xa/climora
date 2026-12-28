import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'package:climora/data/settings_store.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/screens/weather_screen.dart';
import 'package:climora/state/daylight.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/theme/app_theme.dart';
import 'package:climora/theme/climora_colors.dart';
import 'package:climora/widgets/soft_change.dart';
import 'package:climora/widgets/system_bars.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The default from Android 15 on. Android 10 to 14 can do it too.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  if (!kIsWeb) Hive.init((await getApplicationDocumentsDirectory()).path);
  final box = await Hive.openBox<dynamic>(SettingsStore.boxName);
  await dotenv.load();
  await loadDates();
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
  Widget build(BuildContext context, WidgetRef ref) {
    // Not the phone's own dark mode.
    final (:isNight, :isLive) = ref.watch(daylightProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Climora',
      locale: Locale(ref.watch(textsProvider).localeName),
      supportedLocales: AppText.supportedLocales,
      localizationsDelegates: [
        AppText.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: isNight ? darkTheme : lightTheme,
      // [SoftChange] fades instead, also between the pictures.
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder:
          (context, child) => SystemBarStyle(
            child: SoftChange(
              value: context.isDark,
              // Night falls slowly for anyone who happens to be looking.
              duration:
                  isLive
                      ? const Duration(seconds: 2)
                      : SoftChange.refreshDuration,
              child: child!,
            ),
          ),
      home: const WeatherScreen(),
    );
  }
}
