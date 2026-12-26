import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Something that keeps moving in front of the picture in the header.
class SkyMotion extends StatefulWidget {
  const SkyMotion({required this.painter, super.key});

  /// The time is in seconds.
  final CustomPainter Function(ValueNotifier<double> time) painter;

  @override
  State<SkyMotion> createState() => _SkyMotionState();
}

class _SkyMotionState extends State<SkyMotion>
    with SingleTickerProviderStateMixin {
  final _key = UniqueKey();

  /// In seconds. Starts well in, so the first frame is already full of snow.
  final _time = ValueNotifier(100.0);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  bool _still = false;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _update();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  /// Drawing every frame costs battery, so it stops when scrolled out of sight.
  void _update() {
    final shouldRun = _visible && !_still;
    if (shouldRun == _ticker.isActive) return;
    if (shouldRun) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    _time.value += (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction > 0;
    _update();
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
    key: _key,
    onVisibilityChanged: _onVisibilityChanged,
    child: RepaintBoundary(child: CustomPaint(painter: widget.painter(_time))),
  );
}
