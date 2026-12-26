import 'package:material_ui/material_ui.dart';

import 'app_text.dart';

export 'app_text.dart';

/// What the user can choose from. Each language is called by its own name, so
/// people find theirs whatever the app is in now.
enum AppLanguage {
  /// Same as the phone.
  device(null, ''),
  english('en', 'English'),
  german('de', 'Deutsch'),
  spanish('es', 'Español'),
  french('fr', 'Français'),
  portuguese('pt', 'Português (Brasil)');

  const AppLanguage(this.code, this.label);

  final String? code;
  final String label;
}

/// Has dates and numbers work in every language. Needed before the first screen,
/// and in the background, where there are no screens to do it.
Future<void> loadDates() =>
    GlobalMaterialLocalizations.delegate.load(const Locale('en'));

extension AppTextContext on BuildContext {
  AppText get texts => AppText.of(this);
}
