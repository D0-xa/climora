import 'package:material_ui/material_ui.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Animates from zero to [value] the first time it is scrolled into view, and
/// from the old value to the new one whenever it changes after that.
class Reveal extends StatefulWidget {
  const Reveal({required this.value, required this.builder, super.key});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> {
  /// Unique, because the same card can be on two screens at once.
  final _key = UniqueKey();
  bool _seen = false;

  @override
  Widget build(BuildContext context) => VisibilityDetector(
    key: _key,
    onVisibilityChanged: (info) {
      if (mounted && !_seen && info.visibleFraction > 0) {
        setState(() => _seen = true);
      }
    },
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: _seen ? widget.value : 0),
      duration: Durations.extralong4,
      curve: Curves.easeInOut,
      builder: (context, value, _) => widget.builder(context, value),
    ),
  );
}
