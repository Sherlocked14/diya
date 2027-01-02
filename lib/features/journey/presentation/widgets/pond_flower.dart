import 'dart:math';
import 'dart:ui' as ui;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_shape.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One lotus of the pond, which fills the width it is given.
///
/// A lotus takes long to draw, and a pond has many. So each is drawn once and
/// kept as a picture, and only its ripples are drawn anew.
class PondFlower extends StatefulWidget {
  const new({
    required this.prahar,
    required this.openness,
    required this.seed,
    required this.seconds,
    this.isChosen = false,
    super.key,
  });

  final Prahar prahar;

  /// From 0, a bud, to 1, open.
  final double openness;

  /// Turns its leaves and sets its rhythm, so that no two look the same.
  final int seed;

  final ValueListenable<double> seconds;

  /// Whether its ripples are gold.
  final bool isChosen;

  @override
  State<PondFlower> createState() => _PondFlowerState();
}

class _PondFlowerState extends State<PondFlower> {
  _Look? _look;
  ui.Image? _picture;

  /// Keeps the picture until the lotus looks different.
  ui.Image _pictureOf(_Look look) {
    if (_picture case final picture? when _look == look) return picture;
    _picture?.dispose();
    _look = look;
    return _picture = _draw(look);
  }

  @override
  void dispose() {
    _picture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final colors = DiyaColors.of(widget.prahar);
      return CustomPaint(
        size: constraints.biggest,
        painter: _FlowerPainter(
          picture: _pictureOf((
            width: constraints.maxWidth,
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            openness: widget.openness,
            seed: widget.seed,
            colors: colors,
          )),
          ripple: widget.isChosen ? colors.gold : colors.cream,
          light: widget.isChosen ? 0.7 : 0.24,
          seed: widget.seed,
          seconds: widget.seconds,
        ),
      );
    },
  );
}

typedef _Look = ({
  double width,
  double pixelRatio,
  double openness,
  int seed,
  DiyaColors colors,
});

/// How much wider the picture is than the lotus, which glows beyond its petals.
const _pictureWidth = 1.7;

/// Where the lotus stands in its picture, as a share of the height.
const _foot = 0.62;

ui.Image _draw(_Look look) {
  final (:width, :pixelRatio, :openness, :seed, :colors) = look;
  final side = width * _pictureWidth;
  // Open petals are 196 wide in the drawing.
  final scale = width / 196;
  final at = Offset(side / 2, side * _foot);
  final rhythm = seed.toDouble();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  paintLeaf(
    canvas,
    colors,
    at + const Offset(40, 22) * scale,
    radius: 40 * scale,
    turn: rhythm * 1.3,
    shade: 0.2,
  );
  paintLeaf(
    canvas,
    colors,
    at + const Offset(0, 5) * scale,
    radius: 66 * scale,
    turn: 3.9 + rhythm * 0.7,
  );
  canvas
    ..saveLayer(
      Rect.fromLTRB(0, at.dy, side, side),
      Paint()..color = const Color(0x2A000000),
    )
    ..translate(at.dx, at.dy + 6 * scale)
    ..scale(scale, -0.42 * scale);
  paintLotus(canvas, colors, openness: openness, seconds: rhythm, light: 0.5);
  canvas
    ..restore()
    ..translate(at.dx, at.dy)
    ..scale(scale);
  paintLotus(canvas, colors, openness: openness, seconds: rhythm);
  final drawing = recorder.endRecording();
  final pixels = (side * pixelRatio).ceil();
  final picture = drawing.toImageSync(pixels, pixels);
  drawing.dispose();
  return picture;
}

class _FlowerPainter extends CustomPainter {
  const new({
    required this.picture,
    required this.ripple,
    required this.light,
    required this.seed,
    required this.seconds,
  }) : super(repaint: seconds);

  /// The lotus stands this far above the lower edge, on its leaf.
  static const _leafDepth = 14.0;

  final ui.Image picture;
  final Color ripple;
  final double light;
  final int seed;
  final ValueListenable<double> seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    final foot = Offset(size.width / 2, size.height - _leafDepth);
    for (var i = 0; i < 2; i++) {
      final age = (t / 11 + i / 2 + seed * 0.37) % 1;
      final radius = size.width * (0.2 + 0.62 * age);
      canvas.drawOval(
        Rect.fromCenter(
          center: foot + const Offset(0, 3),
          width: radius * 2,
          height: radius * 0.5,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = ripple.withValues(
            alpha: light * (1 - age) * min(1, age * 6),
          ),
      );
    }
    final side = size.width * _pictureWidth;
    final drift = 1.4 * sin(t * 0.63 + seed * 1.9);
    canvas.drawImageRect(
      picture,
      Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
      foot - Offset(side / 2, side * _foot - drift) & Size.square(side),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_FlowerPainter old) =>
      picture != old.picture ||
      ripple != old.ripple ||
      light != old.light ||
      seed != old.seed ||
      seconds != old.seconds;
}
