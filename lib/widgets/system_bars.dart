import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

/// Keeps the clock, the status icons and the navigation buttons readable against
/// the theme's backgrounds.
///
/// Wraps the whole app, so the style is right again after leaving a screen
/// whose app bar sets its own.
class SystemBarStyle extends StatelessWidget {
  const SystemBarStyle({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final icons = dark ? Brightness.light : Brightness.dark;
    // Android 9 and older keep the app above a bar of their own, which is black
    // unless it is told otherwise.
    final insets = MediaQuery.viewPaddingOf(context);
    final isBehind = insets.bottom + insets.left + insets.right > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: icons,
        // What is behind the icons, which is how iOS asks for the same thing.
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: isBehind ? Colors.transparent : null,
        systemNavigationBarIconBrightness: isBehind ? icons : null,
        // Android's own is a flat strip behind the buttons.
        systemNavigationBarContrastEnforced: false,
      ),
      child: child,
    );
  }
}

/// Fades a haze in behind the status bar and the navigation bar while there is
/// more of [child] in that direction, so content dissolves before it reaches the
/// clock or the buttons. At the top, pictures reach the edge.
class SystemBarBackdrop extends StatefulWidget {
  const SystemBarBackdrop({
    required this.color,
    required this.child,
    this.hasAppBar = false,
    super.key,
  });

  final Color color;

  /// Has to contain one vertical scroll view. Rows that scroll sideways, or
  /// inside it, are ignored.
  final Widget child;

  /// An app bar already covers what is behind the status bar.
  final bool hasAppBar;

  @override
  State<SystemBarBackdrop> createState() => _SystemBarBackdropState();
}

class _SystemBarBackdropState extends State<SystemBarBackdrop>
    with TickerProviderStateMixin {
  /// How far from the end of the page the haze is at full strength.
  static const _fadeDistance = 16.0;

  /// Set from the scroll position, so they never run by themselves.
  late final _top = AnimationController(vsync: this);
  late final _bottom = AnimationController(vsync: this);

  @override
  void dispose() {
    _top.dispose();
    _bottom.dispose();
    super.dispose();
  }

  bool _update(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      _top.value = metrics.extentBefore / _fadeDistance;
      _bottom.value = metrics.extentAfter / _fadeDistance;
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
      if (!widget.hasAppBar)
        Positioned(top: 0, left: 0, right: 0, child: _haze(_top)),
      Positioned(
        bottom: 0,
        left: 0,
        right: 0,
        child: _haze(_bottom, atBottom: true),
      ),
    ],
  );

  Widget _haze(Animation<double> strength, {bool atBottom = false}) =>
      IgnorePointer(
        child: AnimatedBuilder(
          animation: strength,
          builder:
              (context, _) => SystemBarHaze(
                color: widget.color,
                strength: strength.value,
                atBottom: atBottom,
              ),
        ),
      );
}

/// A blur and a tint that are strongest at the edge of the screen, and gone a
/// little past the system's bar there.
class SystemBarHaze extends StatelessWidget {
  const SystemBarHaze({
    required this.color,
    required this.strength,
    this.atBottom = false,
    super.key,
  });

  final Color color;

  /// From 0, which costs nothing to draw, to 1.
  final double strength;

  /// Behind the navigation bar, not the status bar.
  final bool atBottom;

  /// A blur can't vary within one filter, so it steps down in bands, thin enough
  /// not to notice. The first is thicker, because the tint hides most of it.
  static const _blurs = [7.0, 5.4, 4.1, 3.0, 2.1, 1.3, 0.7, 0.3];
  static const _firstBand = 6;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final bar = atBottom ? padding.bottom : padding.top;
    if (strength == 0 || bar == 0) return const SizedBox.shrink();

    // Bands that don't start on a whole pixel would leave seams.
    final pixels = MediaQuery.devicePixelRatioOf(context);
    final parts = _firstBand + _blurs.length - 1;
    final part = (bar * 1.4 / parts * pixels).round() / pixels;

    // Not an Opacity widget: a filter inside one can't see what is behind it.
    return BackdropGroup(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: atBottom ? Alignment.bottomCenter : Alignment.topCenter,
            end: atBottom ? Alignment.topCenter : Alignment.bottomCenter,
            colors: [
              for (final alpha in const [0.94, 0.86, 0.62, 0.26, 0.0])
                color.withValues(alpha: alpha * strength),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          verticalDirection:
              atBottom ? VerticalDirection.up : VerticalDirection.down,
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
