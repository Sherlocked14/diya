import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/features/journey/presentation/widgets/lake_frame.dart';
import 'package:diya/features/journey/presentation/widgets/lamp_light.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_shape.dart';
import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the lotus among its leaves, with its reflection and the fireflies that
/// gather as it opens.
class LotusPainter extends CustomPainter {
  const new({
    required this.colors,
    required this.openness,
    required this.seconds,
  }) : super(repaint: seconds);

  final DiyaColors colors;

  /// From 0, a bud, to 1, open.
  final ValueGetter<double> openness;

  /// The slow clock that everything drifts by.
  final ValueListenable<double> seconds;

  static const _scale = 1.28;

  /// Where each firefly keeps to, as shares of the lake, and its own rhythm.
  static final List<(Offset, double)> _fireflies = () {
    final random = Random(8);
    return [
      for (var i = 0; i < 13; i++)
        (
          Offset(random.nextDouble(), random.nextDouble()),
          random.nextDouble() * 2 * pi,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final frame = LakeFrame.of(size);
    frame.draw(canvas, () => _paintAll(canvas, frame.view, seconds.value));
  }

  void _paintAll(Canvas canvas, Rect view, double t) {
    final openness = this.openness();
    final x = LakeFrame.lotus.dx;
    final y = LakeFrame.lotus.dy + 1.6 * sin(t * 0.63);
    canvas
      ..save()
      ..clipRect(view);
    _paintRipples(canvas, Offset(x, y + 4), t);
    for (final (at, radius, turn, shade) in [
      (Offset(92, y + 30), 46.0, 0.5, 0.0),
      (Offset(304, y + 18), 38.0, 2.6, 0.2),
      (Offset(226, y + 46), 30.0, 1.2, 0.3),
    ]) {
      paintLeaf(canvas, colors, at, radius: radius, turn: turn, shade: shade);
    }
    canvas
      ..saveLayer(
        Rect.fromLTWH(30, y, 330, 80),
        Paint()..color = const Color(0x33000000),
      )
      ..translate(x, y + 6)
      ..scale(_scale, -0.42 * _scale);
    paintLotus(canvas, colors, openness: openness, seconds: t, light: 0.5);
    canvas.restore();
    paintLeaf(canvas, colors, Offset(x, y + 5), radius: 64, turn: 3.9);
    canvas
      ..save()
      ..translate(x, y)
      // It breathes.
      ..scale(_scale * (1 + 0.012 * sin(t * 0.63)));
    paintLotus(canvas, colors, openness: openness, seconds: t);
    canvas.restore();
    _paintFireflies(canvas, view, openness, t);
    canvas.restore();
  }

  void _paintRipples(Canvas canvas, Offset center, double t) {
    for (var i = 0; i < 3; i++) {
      final age = (t / 10 + i / 3) % 1;
      final radius = 20 + 170 * age;
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2,
          height: radius * 0.48,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = colors.cream.withValues(
            alpha: 0.34 * (1 - age) * min(1, age * 6),
          ),
      );
    }
  }

  void _paintFireflies(Canvas canvas, Rect view, double openness, double t) {
    // They come out as the sky darkens, and there are none by day.
    final dark = (1 - 4 * colors.skyTop.computeLuminance()).clamp(0.0, 1.0);
    if (dark == 0) return;
    final count = 4 + ((_fireflies.length - 4) * openness).round();
    for (final (home, rhythm) in _fireflies.take(count)) {
      final light = dark * (0.5 + 0.5 * sin(t * 0.8 + rhythm));
      final at = Offset(
        view.left + home.dx * view.width + 18 * sin(t * 0.23 + rhythm),
        lerpDouble(330, 620, home.dy)! + 14 * sin(t * 0.31 + rhythm),
      );
      paintGlow(canvas, at, 9, LampShape.flameColor, 0.5 * light);
      canvas.drawCircle(
        at,
        1.2,
        Paint()..color = colors.cream.withValues(alpha: light),
      );
    }
  }

  @override
  bool shouldRepaint(LotusPainter old) => true;
}
