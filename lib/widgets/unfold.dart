import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'soft_change.dart';

/// Makes room for a card that comes and goes with the weather, instead of
/// pushing everything below it down at once.
///
/// If it is above what the user is looking at, the page scrolls along, so that
/// stays where it is.
class Unfold extends StatefulWidget {
  const Unfold({required this.gap, this.child, super.key});

  /// Space below the card, which comes and goes with it.
  final double gap;

  /// The card, or null while there is none.
  final Widget? child;

  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: SoftChange.refreshDuration,
    // Already open the first time.
    value: widget.child == null ? 0 : 1,
  )..addStatusListener((status) {
    if (status.isDismissed) setState(() => _last = null);
  });
  late final _size = CurvedAnimation(
    parent: _controller,
    curve: SoftChange.curve,
  );
  // Comes in once most of the room is there, and leaves first.
  late final _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.4, 1),
  );

  /// Shown until it has folded away.
  late Widget? _last = widget.child;
  bool _keepPlace = false;

  @override
  void didUpdateWidget(Unfold old) {
    super.didUpdateWidget(old);
    if (widget.child != null) _last = widget.child;
    if ((old.child == null) == (widget.child == null)) return;
    _keepPlace = _isAbovePage;
    widget.child == null ? _controller.reverse() : _controller.forward();
  }

  bool get _isAbovePage {
    final box = context.findRenderObject();
    final page = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || page == null || !box.hasSize) return false;
    final bottom = box.localToGlobal(
      Offset(0, box.size.height),
      ancestor: page,
    );
    return bottom.dy <= MediaQuery.viewPaddingOf(context).top;
  }

  @override
  void dispose() {
    _size.dispose();
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    return _Room(
      size: _size,
      position: _keepPlace ? Scrollable.maybeOf(context)?.position : null,
      child:
          last == null
              ? const SizedBox(width: double.infinity)
              : FadeTransition(
                opacity: _opacity,
                child: Padding(
                  padding: EdgeInsets.only(bottom: widget.gap),
                  child: last,
                ),
              ),
    );
  }
}

class _Room extends SingleChildRenderObjectWidget {
  const _Room({
    required this.size,
    required this.position,
    required super.child,
  });

  final Animation<double> size;

  /// Scrolled along with the height, if set.
  final ScrollPosition? position;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoom(size)..position = position;

  @override
  void updateRenderObject(BuildContext context, _RenderRoom renderObject) =>
      renderObject.position = position;
}

class _RenderRoom extends RenderProxyBox {
  _RenderRoom(this._factor);

  final Animation<double> _factor;
  ScrollPosition? position;
  double? _height;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _factor.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _factor.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    final height = child!.size.height * _factor.value;
    size = constraints.constrain(Size(child!.size.width, height));
    final before = _height;
    _height = height;
    // The page paints after this, so it never shows the wrong place.
    if (before != null && before != height) {
      position?.correctBy(height - before);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final full = child!.getDryLayout(constraints);
    return constraints.constrain(Size(full.width, full.height * _factor.value));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_factor.value == 0) return;
    if (_factor.value == 1) return super.paint(context, offset);
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}
