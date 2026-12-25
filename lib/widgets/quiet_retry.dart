import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/state/forecast.dart';

/// Keeps trying to load the weather while [active], and pauses in the
/// background.
///
/// Meant for a lost connection only. Requests that get through count towards
/// the API quota, so any other failure waits for the user.
///
/// It stays in the tree while inactive, because adding it around [child] later
/// would reset the scroll position.
class QuietRetry extends ConsumerStatefulWidget {
  const QuietRetry({required this.active, required this.child, super.key});

  final bool active;
  final Widget child;

  @override
  ConsumerState<QuietRetry> createState() => _QuietRetryState();
}

class _QuietRetryState extends ConsumerState<QuietRetry> {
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
    if (widget.active) _schedule();
  }

  @override
  void didUpdateWidget(QuietRetry old) {
    super.didUpdateWidget(old);
    if (widget.active == old.active) return;
    _timer?.cancel();
    _attempts = 0;
    if (widget.active && !_inBackground) _schedule();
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
    if (widget.active) _try();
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
    if (mounted && widget.active && !_inBackground) _schedule();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
