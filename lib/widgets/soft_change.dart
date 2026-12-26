import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Fades from how [child] looked to how it looks now whenever [value] changes,
/// so that new weather doesn't flash onto the screen.
///
/// It fades out a picture of the last frame instead of keeping two children, so
/// the child keeps its state, such as how far a list is scrolled.
class SoftChange extends StatefulWidget {
  const SoftChange({
    required this.value,
    required this.child,
    this.duration = refreshDuration,
    super.key,
  });

  /// For anything else that changes with the weather, to stay in step.
  static const refreshDuration = Duration(milliseconds: 600);
  static const curve = Curves.easeInOut;

  final Object value;
  final Widget child;
  final Duration duration;

  @override
  State<SoftChange> createState() => _SoftChangeState();
}

class _SoftChangeState extends State<SoftChange>
    with SingleTickerProviderStateMixin {
  final _key = GlobalKey();

  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..addStatusListener((status) {
    if (status.isCompleted) setState(_forget);
  });
  late final _opacity = ReverseAnimation(
    CurvedAnimation(parent: _controller, curve: SoftChange.curve),
  );

  /// How it looked before the change.
  ui.Image? _before;

  @override
  void didUpdateWidget(SoftChange old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    final render = _key.currentContext?.findRenderObject();
    // Nothing has been painted since, so this is still the last frame.
    final before =
        render is _RenderPictureOnTop ? render.capture(View.of(context)) : null;
    _forget();
    if (before == null) return;
    _before = before;
    _controller
      ..duration = widget.duration
      ..forward(from: 0);
  }

  void _forget() {
    _before?.dispose();
    _before = null;
  }

  @override
  void dispose() {
    _controller.dispose();
    _forget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PictureOnTop(
    key: _key,
    picture: _before,
    opacity: _opacity,
    child: widget.child,
  );
}

class _PictureOnTop extends SingleChildRenderObjectWidget {
  const _PictureOnTop({
    required this.picture,
    required this.opacity,
    required super.child,
    super.key,
  });

  final ui.Image? picture;
  final Animation<double> opacity;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPictureOnTop(picture, opacity);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPictureOnTop renderObject,
  ) => renderObject.picture = picture;
}

class _RenderPictureOnTop extends RenderProxyBox {
  _RenderPictureOnTop(this._picture, this._opacity);

  final Animation<double> _opacity;

  /// Pixels per dp in the last [capture].
  double _pixelRatio = 1;

  ui.Image? _picture;
  set picture(ui.Image? picture) {
    if (picture == _picture) return;
    _picture = picture;
    markNeedsPaint();
  }

  // Gives it a layer of its own, to take the picture from.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _opacity.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _opacity.removeListener(markNeedsPaint);
    super.detach();
  }

  /// Null when it isn't on screen, where a picture would only take up memory.
  ui.Image? capture(ui.FlutterView view) {
    final layer = this.layer;
    if (layer is! OffsetLayer || !layer.attached || !hasSize || size.isEmpty) {
      return null;
    }
    final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
    if (!screen.overlaps(localToGlobal(Offset.zero) & size)) return null;
    _pixelRatio = view.devicePixelRatio;
    return layer.toImageSync(Offset.zero & size, pixelRatio: _pixelRatio);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final picture = _picture;
    if (picture == null || _opacity.value == 0) return;
    final from =
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble());
    // At its own size, because the child's may have changed.
    final to = offset & (from.size / _pixelRatio);
    context.canvas
      ..save()
      ..clipRect(offset & size)
      ..drawImageRect(
        picture,
        from,
        to,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, _opacity.value)
          ..filterQuality = FilterQuality.low,
      )
      ..restore();
  }
}
