import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

/// Keeps the clock and status icons readable against the theme's backgrounds.
///
/// Wraps the whole app, so the style is right again after leaving a screen
/// whose app bar sets its own.
class StatusBarStyle extends StatelessWidget {
  const StatusBarStyle({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        // What is behind the icons, which is how iOS asks for the same thing.
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: child,
    );
  }
}

/// Fades a bar in behind the status bar once [child] is scrolled, so content
/// doesn't show through the clock. At the top, pictures reach the edge.
class StatusBarBackdrop extends StatefulWidget {
  const StatusBarBackdrop({
    required this.color,
    required this.child,
    super.key,
  });

  final Color color;

  /// Has to contain one vertical scroll view. Rows that scroll sideways, or
  /// inside it, are ignored.
  final Widget child;

  @override
  State<StatusBarBackdrop> createState() => _StatusBarBackdropState();
}

class _StatusBarBackdropState extends State<StatusBarBackdrop>
    with SingleTickerProviderStateMixin {
  /// How far to scroll before the bar is solid.
  static const _fadeDistance = 16.0;

  /// Set from the scroll position, so it never runs by itself.
  late final _opacity = AnimationController(vsync: this);

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  bool _update(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      _opacity.value = metrics.pixels / _fadeDistance;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      // The metrics also change without scrolling, such as when the screen is
      // rotated and everything fits.
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _update(n.metrics, n.depth),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _update(n.metrics, n.depth),
          child: widget.child,
        ),
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: MediaQuery.paddingOf(context).top,
        child: IgnorePointer(
          child: FadeTransition(
            opacity: _opacity,
            child: ColoredBox(color: widget.color),
          ),
        ),
      ),
    ],
  );
}
