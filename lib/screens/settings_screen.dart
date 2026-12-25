import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/models/units.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/widgets/open_weather_credit.dart';
import 'package:climora/widgets/settings_group.dart';

import 'feedback_screen.dart';
import 'privacy_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final setUnits = ref.read(unitsProvider.notifier).set;
    final version = ref.watch(appInfoProvider).value?.version;

    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

    return SettingsPage(
      title: 'Settings',
      children: [
        SettingsGroup(
          title: 'Units',
          children: [
            SettingsChoice(
              icon: Icons.thermostat_outlined,
              title: 'Temperature',
              value: units.temperature,
              options: const {
                TemperatureUnit.celsius: 'Celsius (°C)',
                TemperatureUnit.fahrenheit: 'Fahrenheit (°F)',
              },
              onChanged: (unit) => setUnits(units.copyWith(temperature: unit)),
            ),
            SettingsChoice(
              icon: Icons.air,
              title: 'Wind',
              value: units.wind,
              options: const {
                WindUnit.kmh: 'Kilometres per hour (km/h)',
                WindUnit.mph: 'Miles per hour (mph)',
                WindUnit.metresPerSecond: 'Metres per second (m/s)',
                WindUnit.knots: 'Knots (kn)',
              },
              onChanged: (unit) => setUnits(units.copyWith(wind: unit)),
            ),
            SettingsChoice(
              icon: Icons.speed,
              title: 'Pressure',
              value: units.pressure,
              options: const {
                PressureUnit.mbar: 'Millibars (mbar)',
                PressureUnit.inHg: 'Inches of mercury (inHg)',
                PressureUnit.mmHg: 'Millimetres of mercury (mmHg)',
              },
              onChanged: (unit) => setUnits(units.copyWith(pressure: unit)),
            ),
            SettingsChoice(
              icon: Icons.water_drop_outlined,
              title: 'Precipitation',
              value: units.precipitation,
              options: const {
                PrecipitationUnit.mm: 'Millimetres (mm)',
                PrecipitationUnit.inches: 'Inches (in)',
              },
              onChanged:
                  (unit) => setUnits(units.copyWith(precipitation: unit)),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Display',
          children: [
            SettingsChoice(
              icon: Icons.brightness_6_outlined,
              title: 'Theme',
              value: ref.watch(themeProvider),
              options: const {
                ThemeChoice.device: 'Same as the phone',
                ThemeChoice.light: 'Light',
                ThemeChoice.dark: 'Dark',
              },
              onChanged: ref.read(themeProvider.notifier).set,
            ),
            SettingsChoice(
              icon: Icons.schedule,
              title: 'Time',
              value: ref.watch(clockProvider),
              options: const {
                ClockChoice.device: 'Same as the phone',
                ClockChoice.twelveHour: '12-hour (2:00 PM)',
                ClockChoice.twentyFourHour: '24-hour (14:00)',
              },
              onChanged: ref.read(clockProvider.notifier).set,
            ),
          ],
        ),
        SettingsGroup(
          title: 'About',
          children: [
            if (ref.watch(feedbackApiProvider).isAvailable)
              SettingsTile(
                icon: Icons.feedback_outlined,
                title: 'Send feedback',
                onTap: () => open(const FeedbackScreen()),
              ),
            SettingsTile(
              icon: Icons.lock_outline,
              title: 'Privacy',
              onTap: () => open(const PrivacyScreen()),
            ),
            SettingsTile(
              icon: Icons.description_outlined,
              title: 'Licences',
              onTap:
                  () => showLicensePage(
                    context: context,
                    applicationName: 'Climora',
                    applicationVersion: version,
                  ),
            ),
            SettingsTile(
              icon: Icons.info_outline,
              title: 'Version',
              subtitle: version ?? '…',
            ),
          ],
        ),
        const Center(child: OpenWeatherCredit()),
      ],
    );
  }
}
