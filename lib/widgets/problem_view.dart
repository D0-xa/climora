import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/failure_text.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';

/// Shown instead of the weather when there is nothing to show.
class ProblemView extends ConsumerWidget {
  const ProblemView({this.failure, super.key});

  /// Null when the device's location is what is missing.
  final WeatherFailure? failure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = this.failure;
    final colors = context.colors;
    void retry() => ref.read(forecastProvider.notifier).refresh(retrying: true);

    if (failure == WeatherFailure.offline) {
      ref.listen(onlineProvider, (before, after) {
        // Only when a lost connection returns. Otherwise a weather service that
        // is down would be retried over and over.
        if (before?.value == false && after.value == true) retry();
      });
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 12,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.outline),
            Text(
              failure == null
                  ? 'Unable to show weather for your current location'
                  : describeFailure(failure),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            Text(
              switch (failure) {
                null => "Please check your device's location settings",
                WeatherFailure.offline || WeatherFailure.timeout =>
                  'Check your connection and try again',
                _ => 'Weather data is currently unavailable',
              },
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 4),
            ElevatedButton.icon(
              onPressed: retry,
              icon: Transform.flip(
                flipX: true,
                child: const Icon(Icons.replay_rounded),
              ),
              label: const Text('Try again'),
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
