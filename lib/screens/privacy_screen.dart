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
      'If you allow it, the app reads your location while it is open and uses '
          'it to get the weather there from OpenWeather. While it is closed, it '
          'only does so if you turn on "Follow my location". Without your '
          'location, you can search for a city instead.',
    ),
    (
      'Notifications',
      'If you turn them on, your phone checks the weather about every 30 minutes, '
          'also while the app is closed. It asks for the place you last opened '
          'the app with. With "Follow my location", it reads your location for '
          'this, also while the app is closed or not in use. Your phone '
          'decides by itself what to notify you about, so no list of who gets '
          'notifications is kept anywhere.',
    ),
    (
      'What OpenWeather receives',
      'The places you view and what you type in the search bar, but not your IP '
          'address. OpenWeather handles this under its own privacy policy.',
    ),
    (
      'On the way there',
      'Everything the app sends goes through a small server of the developer. '
          'It passes it on and keeps no record. It runs at Cloudflare, which can '
          'see your IP address, like any website you visit, and handles it under '
          'its own privacy policy.',
    ),
    (
      'What stays on your phone',
      'Your settings, saved cities, last location and last forecast. Your phone '
          'may include them in its own backups. Clearing the app\'s data or '
          'uninstalling it removes them from the phone.',
    ),
    (
      'Feedback',
      'If you send feedback, the message, your email address and a screenshot '
          'if you add them, and the versions of the app and the phone\'s system '
          'are saved in a private Google Sheet and Drive folder that the '
          'developer reads. The app can only open the picture you pick, and '
          'removes hidden details from it, such as where it was taken. Nothing '
          'is sent until you press Send.',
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
