import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/data/weather_exception.dart';
import 'package:climora/format/failure_text.dart';
import 'package:climora/state/forecast.dart';
import 'package:climora/theme/climora_colors.dart';

/// Shown instead of the weather when there is nothing to show.
class ProblemView extends ConsumerWidget {
  const ProblemView({this.failure, this.isRetrying = false, super.key});

  /// Null when the device's location is what is missing.
  final WeatherFailure? failure;

  /// Whether to show a spinner instead, while the retries carry on.
  final bool isRetrying;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = this.failure;
    final colors = context.colors;
    void retry() => ref.read(forecastProvider.notifier).refresh(retrying: true);

    final view = Center(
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
                WeatherFailure.offline ||
                WeatherFailure.timeout => 'Check your connection and try again',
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

    // Only a lost connection. Requests that get through count towards the API
    // quota, so any other failure waits for the user.
    final content = isRetrying ? const Spinner() : view;
    return failure == WeatherFailure.offline
        ? _QuietRetry(child: content)
        : content;
  }
}

/// Shown while the weather loads.
class Spinner extends StatelessWidget {
  const Spinner({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator.adaptive(
      valueColor: AlwaysStoppedAnimation(context.colors.accent),
    ),
  );
}

/// Keeps trying to load the weather while [child] is on screen.
class _QuietRetry extends ConsumerStatefulWidget {
  const _QuietRetry({required this.child});

  final Widget child;

  @override
  ConsumerState<_QuietRetry> createState() => _QuietRetryState();
}

class _QuietRetryState extends ConsumerState<_QuietRetry> {
  /// The last one repeats.
  static const _delays = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
  ];

  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  int _attempts = 0;
  bool _trying = false;
  bool _inBackground = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _pause, onShow: _resume);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _pause() {
    _inBackground = true;
    _timer?.cancel();
  }

  /// Tries at once, because people often come back from fixing the connection.
  void _resume() {
    _inBackground = false;
    _attempts = 0;
    _try();
  }

  void _schedule() {
    final delay = _delays[_attempts.clamp(0, _delays.length - 1)];
    _attempts++;
    _timer?.cancel();
    _timer = Timer(delay, _try);
  }

  Future<void> _try() async {
    if (_trying) return;
    _trying = true;
    await ref.read(forecastProvider.notifier).retryQuietly();
    _trying = false;
    if (mounted && !_inBackground) _schedule();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
