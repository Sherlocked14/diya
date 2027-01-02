import 'package:material_ui/material_ui.dart';

/// Fits the drawing of the lake into any shape. The lotus always fits whole,
/// and the sky and the water run on to the edges.
class LakeFrame {
  factory of(Size size) {
    final scale = (size.width / _width).clamp(0.0, size.height / _leastHeight);
    return LakeFrame._(
      scale,
      Rect.fromLTRB(
        lotus.dx - size.width / scale / 2,
        _bottom - size.height / scale,
        lotus.dx + size.width / scale / 2,
        _bottom,
      ),
    );
  }

  const new _(this.scale, this.view);

  /// Where the lotus lies, in the drawing's own units.
  static const lotus = Offset(195, 598);

  /// Where the water meets the sky.
  static const double horizon = 432;

  static const double _width = 390;
  static const double _bottom = 700;

  /// Leaves room for the sun above the hills.
  static const double _leastHeight = 480;

  final double scale;

  /// The part of the drawing that is seen.
  final Rect view;

  /// How far below the top of the picture [y] of the drawing lies.
  double fromTop(double y) => (y - view.top) * scale;

  /// Runs [paint] with the canvas in the drawing's own units.
  void draw(Canvas canvas, VoidCallback paint) {
    canvas
      ..save()
      ..scale(scale)
      ..translate(-view.left, -view.top);
    paint();
    canvas.restore();
  }
}
