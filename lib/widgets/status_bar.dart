import 'dart:ui';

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

/// Fades a haze in behind the status bar once [child] is scrolled, so content
/// dissolves before it reaches the clock. At the top, pictures reach the edge.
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
  /// How far to scroll before the haze is at full strength.
  static const _fadeDistance = 16.0;

  /// Set from the scroll position, so it never runs by itself.
  late final _strength = AnimationController(vsync: this);

  @override
  void dispose() {
    _strength.dispose();
    super.dispose();
  }

  bool _update(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      _strength.value = metrics.pixels / _fadeDistance;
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
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _strength,
            builder:
                (context, _) => StatusBarHaze(
                  color: widget.color,
                  strength: _strength.value,
                ),
          ),
        ),
      ),
    ],
  );
}

/// A blur and a tint that are strongest at the top edge of the screen, and gone
/// a little below the status bar.
class StatusBarHaze extends StatelessWidget {
  const StatusBarHaze({required this.color, required this.strength, super.key});

  final Color color;

  /// From 0, which costs nothing to draw, to 1.
  final double strength;

  /// A blur can't vary within one filter, so it steps down in bands, thin enough
  /// not to notice. The first is thicker, because the tint hides most of it.
  static const _blurs = [7.0, 5.4, 4.1, 3.0, 2.1, 1.3, 0.7, 0.3];
  static const _firstBand = 6;

  @override
  Widget build(BuildContext context) {
    final statusBar = MediaQuery.paddingOf(context).top;
    if (strength == 0 || statusBar == 0) return const SizedBox.shrink();

    // Bands that don't start on a whole pixel would leave seams.
    final pixels = MediaQuery.devicePixelRatioOf(context);
    final parts = _firstBand + _blurs.length - 1;
    final part = (statusBar * 1.4 / parts * pixels).round() / pixels;

    // Not an Opacity widget: a filter inside one can't see what is behind it.
    return BackdropGroup(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              for (final alpha in const [0.94, 0.86, 0.62, 0.26, 0.0])
                color.withValues(alpha: alpha * strength),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, blur) in _blurs.indexed)
              ClipRect(
                child: BackdropFilter.grouped(
                  filter: ImageFilter.blur(
                    sigmaX: blur * strength,
                    sigmaY: blur * strength,
                  ),
                  child: SizedBox(
                    height: i == 0 ? part * _firstBand : part,
                    width: double.infinity,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
