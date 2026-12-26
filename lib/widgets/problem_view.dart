import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/device_location.dart';
import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/names.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/location.dart';
import 'package:climora/theme/climora_colors.dart';

/// Shown instead of the weather when it could not be loaded.
class ProblemView extends ConsumerWidget {
  const ProblemView(this.failure, {super.key});

  final WeatherFailure failure;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Message(
    icon: Icons.error_outline,
    title: context.texts.failure(failure),
    text: switch (failure) {
      WeatherFailure.offline ||
      WeatherFailure.timeout => context.texts.checkConnection,
      _ => context.texts.dataUnavailable,
    },
    button: context.texts.tryAgain,
    buttonIcon: Icons.refresh_rounded,
    onPressed:
        () => ref.read(forecastProvider.notifier).refresh(retrying: true),
  );
}

/// Shown until the device has been located or a city picked, so also on the
/// first launch. It says what the location is for before the system asks.
class LocationNeededView extends ConsumerWidget {
  const LocationNeededView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem =
        ref.watch(locationProvider.select((s) => s.problem)) ??
        LocationProblem.unavailable;
    final texts = context.texts;
    final isNew = problem == LocationProblem.permissionNeeded;

    return _Message(
      icon: isNew ? Icons.location_on_outlined : Icons.location_off_outlined,
      title:
          isNew
              ? texts.seeWeatherHere
              : texts.locationProblem(problem),
      text: switch (problem) {
        LocationProblem.permissionNeeded =>
          texts.locationWhy,
        LocationProblem.permissionDenied || LocationProblem.permissionBlocked =>
          texts.locationAllow,
        LocationProblem.serviceOff =>
          texts.locationTurnOn,
        LocationProblem.unavailable => texts.locationTryAgain,
      },
      button:
          problem == LocationProblem.unavailable
              ? texts.tryAgain
              : texts.useMyLocation,
      buttonIcon: Icons.my_location_rounded,
      onPressed:
          () => ref
              .read(forecastProvider.notifier)
              .showDeviceLocation(ask: true),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.button,
    required this.buttonIcon,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String text;
  final String button;
  final IconData buttonIcon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 12,
          children: [
            Icon(icon, size: 48, color: colors.outline),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 4),
            ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(buttonIcon),
              label: Text(button),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                padding: const EdgeInsets.symmetric(horizontal: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown while trying again after a problem.
class Spinner extends StatelessWidget {
  const Spinner({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator.adaptive(
      valueColor: AlwaysStoppedAnimation(context.colors.accent),
    ),
  );
}
