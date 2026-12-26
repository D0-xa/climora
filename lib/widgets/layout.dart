import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

/// From this width up, the page is split into two columns.
const twoPaneWidth = 840.0;

/// Text and cards get hard to scan when stretched wider than this.
const _maxPaneWidth = 640.0;

const pagePadding = 16.0;
const sectionGap = 18.0;
const cardGap = 12.0;

/// How wide [text] is on one line at the user's text size, for choosing a layout
/// by what fits.
double textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width.ceilToDouble();
}

/// Centres [first] above [second], or puts them side by side when there is
/// room.
class PaneLayout extends StatelessWidget {
  const PaneLayout({required this.first, required this.second, super.key});

  final List<Widget> first;
  final List<Widget> second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoPanes = constraints.maxWidth >= twoPaneWidth;
        return Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: twoPanes ? _maxPaneWidth * 2 : _maxPaneWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePadding),
              child:
                  twoPanes
                      ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 24,
                        children: [
                          Expanded(child: _column(first)),
                          Expanded(child: _column(second)),
                        ],
                      )
                      : _column([...first, ...second]),
            ),
          ),
        );
      },
    );
  }

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: sectionGap,
    children: children,
  );
}

/// Fits as many equal columns as there is room for. Cards in a row share the
/// height of the tallest, so none has to guess its own.
class CardGrid extends StatelessWidget {
  const CardGrid({required this.children, super.key});

  /// Chosen so that a 320 dp phone still gets two columns at normal text size.
  static const _minCardWidth = 138.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final minWidth = _minCardWidth * math.max(1, context.textScale);

    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = (constraints.maxWidth + cardGap) ~/ (minWidth + cardGap);
        var columns = fits.clamp(1, children.length);
        // Avoid a single card left over on the last row.
        if (columns > 2 && children.length % columns == 1) columns--;

        return Column(
          spacing: cardGap,
          children: [
            for (var i = 0; i < children.length; i += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: cardGap,
                  children: [
                    for (final child in children.skip(i).take(columns))
                      Expanded(child: child),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Reads [label] aloud instead of the separate texts and pictures in [child],
/// which make little sense one by one.
class Spoken extends StatelessWidget {
  const Spoken({required this.label, required this.child, super.key});

  /// The parts of the sentence. Empty ones are left out.
  final List<String> label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label.where((part) => part.isNotEmpty).join(', '),
    excludeSemantics: true,
    child: child,
  );
}

class Section extends StatelessWidget {
  const Section({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;

  /// A button beside the title.
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: cardGap,
    children: [
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall!.copyWith(color: context.colors.heading),
              ),
            ),
          ),
          if (trailing case final trailing?) trailing,
        ],
      ),
      child,
    ],
  );
}

class WeatherCard extends StatelessWidget {
  const WeatherCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.card,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

/// The high and low temperature, with the low toned down.
class HighLow extends StatelessWidget {
  const HighLow({required this.max, required this.min, this.style, super.key});

  final String max;
  final String min;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: max,
      children: [
        TextSpan(text: '/$min', style: TextStyle(color: context.colors.muted)),
      ],
    ),
    style: style,
    textAlign: TextAlign.end,
    maxLines: 1,
  );
}
