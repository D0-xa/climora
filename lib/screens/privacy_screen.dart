import 'package:material_ui/material_ui.dart';

import 'package:climora/l10n/l10n.dart';
import 'package:climora/widgets/settings_group.dart';

/// What the app does with people's data. Update it along with the code that
/// sends or saves anything, in every language.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return SettingsPage(
      title: texts.privacy,
      children: [
        for (final (title, text) in [
          (texts.privacyShortTitle, texts.privacyShort),
          (texts.privacyLocationTitle, texts.privacyLocation),
          (texts.notifications, texts.privacyNotifications),
          (texts.privacyOpenWeatherTitle, texts.privacyOpenWeather),
          (texts.privacyProxyTitle, texts.privacyProxy),
          (texts.privacyPhoneTitle, texts.privacyPhone),
          (texts.privacyFeedbackTitle, texts.privacyFeedback),
        ])
          SettingsGroup(
            title: title,
            children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(text)),
            ],
          ),
      ],
    );
  }
}
