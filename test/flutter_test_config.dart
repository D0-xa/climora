import 'dart:async';

import 'package:climora/l10n/l10n.dart';

/// Runs before every test file, as `main` does before the app.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadDates();
  await testMain();
}
