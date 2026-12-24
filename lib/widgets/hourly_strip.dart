import 'package:material_ui/material_ui.dart';

import 'package:climora/theme/climora_colors.dart';

/// A sideways-scrolling row of hours, as tall as its content needs.
class HourlyStrip extends StatefulWidget {
  const HourlyStrip({
    required this.count,
    required this.itemWidth,
    required this.gap,
    required this.itemBuilder,
    this.firstVisible = 0,
    this.padding = 0,
    super.key,
  });

  final int count;

  /// Room for an hour's text at normal size. Grows and shrinks with the text.
  final double itemWidth;

  /// Space between hours. Stays the same at every text size, because icons and
  /// bars do too, and would otherwise nearly touch when the text is small.
  final double gap;
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// Which hour to start at.
  final int firstVisible;

  /// Space before the first hour and after the last.
  final double padding;

  @override
  State<HourlyStrip> createState() => _HourlyStripState();
}

class _HourlyStripState extends State<HourlyStrip> {
  ScrollController? _controller;

  double get _itemWidth => widget.itemWidth * context.textScale + widget.gap;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Not in initState, because the offset depends on the text size.
    _controller ??= ScrollController(
      initialScrollOffset: widget.firstVisible * _itemWidth,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: widget.padding),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < widget.count; i++)
          SizedBox(width: _itemWidth, child: widget.itemBuilder(context, i)),
      ],
    ),
  );
}
