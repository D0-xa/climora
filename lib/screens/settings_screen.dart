import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/l10n/l10n.dart';
import 'package:climora/models/units.dart';
import 'package:climora/state/services.dart';
import 'package:climora/state/settings.dart';
import 'package:climora/widgets/notification_settings.dart';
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
    final texts = context.texts;
    final version = ref.watch(appInfoProvider).value?.version;

    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

    return SettingsPage(
      title: texts.settings,
      children: [
        // iOS decides by itself when an app may check, which needs its own way.
        if (defaultTargetPlatform == TargetPlatform.android)
          const NotificationSettings(),
        SettingsGroup(
          title: texts.units,
          children: [
            SettingsChoice(
              icon: Icons.thermostat_outlined,
              title: texts.temperature,
              value: units.temperature,
              options: {
                TemperatureUnit.celsius: texts.celsius,
                TemperatureUnit.fahrenheit: texts.fahrenheit,
              },
              onChanged: (unit) => setUnits(units.copyWith(temperature: unit)),
            ),
            SettingsChoice(
              icon: Icons.air,
              title: texts.wind,
              value: units.wind,
              options: {
                WindUnit.kmh: texts.kmh,
                WindUnit.mph: texts.mph,
                WindUnit.metresPerSecond: texts.metresPerSecond,
                WindUnit.knots: texts.knots,
              },
              onChanged: (unit) => setUnits(units.copyWith(wind: unit)),
            ),
            SettingsChoice(
              icon: Icons.speed,
              title: texts.pressure,
              value: units.pressure,
              options: {
                PressureUnit.mbar: texts.mbar,
                PressureUnit.inHg: texts.inHg,
                PressureUnit.mmHg: texts.mmHg,
              },
              onChanged: (unit) => setUnits(units.copyWith(pressure: unit)),
            ),
            SettingsChoice(
              icon: Icons.water_drop_outlined,
              title: texts.precipitation,
              value: units.precipitation,
              options: {
                PrecipitationUnit.mm: texts.mm,
                PrecipitationUnit.inches: texts.inches,
              },
              onChanged:
                  (unit) => setUnits(units.copyWith(precipitation: unit)),
            ),
          ],
        ),
        SettingsGroup(
          title: texts.display,
          children: [
            SettingsChoice(
              icon: Icons.translate,
              title: texts.language,
              value: ref.watch(languageChoiceProvider),
              options: {
                for (final language in AppLanguage.values)
                  language:
                      language == AppLanguage.device
                          ? texts.sameAsPhone
                          : language.label,
              },
              onChanged: ref.read(languageChoiceProvider.notifier).set,
            ),
            SettingsChoice(
              icon: Icons.schedule,
              title: texts.time,
              value: ref.watch(clockProvider),
              options: {
                ClockChoice.device: texts.sameAsPhone,
                ClockChoice.twelveHour: texts.twelveHour,
                ClockChoice.twentyFourHour: texts.twentyFourHour,
              },
              onChanged: ref.read(clockProvider.notifier).set,
            ),
          ],
        ),
        SettingsGroup(
          title: texts.about,
          children: [
            SettingsTile(
              icon: Icons.feedback_outlined,
              title: texts.sendFeedback,
              onTap: () => open(const FeedbackScreen()),
            ),
            SettingsTile(
              icon: Icons.lock_outline,
              title: texts.privacy,
              onTap: () => open(const PrivacyScreen()),
            ),
            SettingsTile(
              icon: Icons.description_outlined,
              title: texts.licences,
              onTap:
                  () => showLicensePage(
                    context: context,
                    applicationName: 'Climora',
                    applicationVersion: version,
                  ),
            ),
            SettingsTile(
              icon: Icons.info_outline,
              title: texts.version,
              subtitle: version ?? '…',
            ),
          ],
        ),
        const Center(child: OpenWeatherCredit()),
      ],
    );
  }
}
