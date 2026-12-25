import 'package:material_ui/material_ui.dart';

import 'package:climora/widgets/settings_group.dart';

/// What the app does with people's data. Update it along with the code that
/// sends or saves anything.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _parts = [
    (
      'In short',
      'Climora has no accounts, no adverts and no tracking.',
    ),
    (
      'Your location',
      'If you allow it, the app reads your location while it is open and sends '
          'it to OpenWeather to get the weather there. Without it, you can '
          'search for a city instead.',
    ),
    (
      'What OpenWeather receives',
      'The places you view and what you type in the search bar. Like any website '
          'you visit, it can also see your IP address. OpenWeather handles this '
          'under its own privacy policy.',
    ),
    (
      'What stays on your phone',
      'Your settings, saved cities, last location and last forecast. Your phone '
          'may include them in its own backups. Clearing the app\'s data or '
          'uninstalling it removes them from the phone.',
    ),
    (
      'Feedback',
      'If you send feedback, the message, your email address if you add one, '
          'and the versions of the app and the phone\'s system are saved in a '
          'private Google Sheet that the developer reads. Nothing is sent until '
          'you press Send.',
    ),
  ];

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: 'Privacy',
    children: [
      for (final (title, text) in _parts)
        SettingsGroup(
          title: title,
          children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(text)),
          ],
        ),
    ],
  );
}
