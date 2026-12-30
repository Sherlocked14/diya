import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/features/journey/presentation/widgets/lake_frame.dart';
import 'package:diya/features/journey/presentation/widgets/lamp_light.dart';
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

  static const _leaf = Color(0xFF5F8A52);
  static const _rose = Color(0xFFD98A93);
  static const _pale = Color(0xFFF7DFD0);
  static const _deep = Color(0xFF9C4660);

  // The angles the petals of each row open to, from the back to the front.
  static const _outer = [-1.42, 1.42, -1.16, 1.16];
  static const _middle = [-0.92, 0.92, -0.62, 0.62, -0.31, 0.31, 0.0];
  static const _inner = [-1.2, 1.2, -0.72, 0.72, -0.26, 0.26];

  static final _leafShape = Path()
    ..arcTo(Rect.fromCircle(center: Offset.zero, radius: 1), 0.22, 5.84, false)
    ..lineTo(0, 0)
    ..close();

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
    final green = Color.lerp(_leaf, colors.wall, 0.55)!;
    Color darker(double share) => Color.lerp(green, colors.wall, share)!;

    canvas
      ..save()
      ..clipRect(view);
    _paintRipples(canvas, Offset(x, y + 4), t);
    _paintLeaf(canvas, Offset(92, y + 30), 46, 0.5, green);
    _paintLeaf(canvas, Offset(304, y + 18), 38, 2.6, darker(0.2));
    _paintLeaf(canvas, Offset(226, y + 46), 30, 1.2, darker(0.3));
    canvas
      ..saveLayer(
        Rect.fromLTWH(30, y, 330, 80),
        Paint()..color = const Color(0x33000000),
      )
      ..translate(x, y + 6)
      ..scale(_scale, -0.42 * _scale);
    _paintLotus(canvas, openness, t, light: 0.5);
    canvas.restore();
    _paintLeaf(canvas, Offset(x, y + 5), 64, 3.9, green);
    canvas
      ..save()
      ..translate(x, y)
      // It breathes.
      ..scale(_scale * (1 + 0.012 * sin(t * 0.63)));
    _paintLotus(canvas, openness, t, light: 1);
    canvas.restore();
    _paintFireflies(canvas, view, openness, t);
    canvas.restore();
  }

  /// Each row of petals begins to open once the one behind it is well on its
  /// way.
  void _paintLotus(
    Canvas canvas,
    double openness,
    double t, {
    required double light,
  }) {
    final outer = _eased(openness * 1.5);
    final middle = _eased((openness - 0.18) * 1.45);
    final inner = _eased((openness - 0.38) * 1.62);
    final rose = Color.lerp(_rose, colors.skyBottom, 0.12)!;
    final pale = Color.lerp(_pale, colors.skyBottom, 0.06)!;
    final deep = Color.lerp(_deep, colors.wall, 0.2)!;
    double mix(double bud, double open, double k) => lerpDouble(bud, open, k)!;

    for (final angle in _outer) {
      final size = Size(19, mix(80, 86, outer));
      _paintPetal(canvas, size, angle * mix(0.12, 1, outer), deep, rose);
    }
    for (final angle in _middle) {
      final size = Size(21, mix(96, 100, middle));
      _paintPetal(canvas, size, angle * mix(0.14, 1, middle), rose, pale);
    }
    paintGlow(
      canvas,
      const Offset(0, -46),
      mix(34, 120, inner),
      LampShape.flameColor,
      light * mix(0.16, 0.5, inner),
    );
    paintFlame(
      canvas,
      Offset(0, -mix(36, 46, inner)),
      3.1 * light * ((inner - 0.12) * 1.3).clamp(0, 1),
      t,
    );
    final tip = Color.lerp(rose, pale, 0.45)!;
    for (final angle in _inner) {
      final size = Size(mix(20, 17, inner), mix(88, 52, inner));
      _paintPetal(canvas, size, angle * mix(0.13, 1, inner), deep, tip);
    }
  }

  void _paintPetal(
    Canvas canvas,
    Size size,
    double angle,
    Color from,
    Color to,
  ) {
    final Size(width: w, height: h) = size;
    final petal = Path()
      ..cubicTo(-w * 1.15, -h * 0.32, -w * 0.85, -h * 0.76, 0, -h)
      ..cubicTo(w * 0.85, -h * 0.76, w * 1.15, -h * 0.32, 0, 0);
    canvas
      ..save()
      ..rotate(angle)
      ..drawPath(
        petal,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [from, to],
          ).createShader(Rect.fromLTRB(-w, -h, w, 0)),
      )
      ..drawPath(petal, _goldLine(0.9, 0.62))
      ..restore();
  }

  void _paintLeaf(
    Canvas canvas,
    Offset at,
    double radius,
    double turn,
    Color color,
  ) => canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(radius, radius * 0.3)
    ..rotate(turn)
    ..drawPath(_leafShape, Paint()..color = color)
    ..drawPath(_leafShape, _goldLine(1.2 / radius, 0.4))
    ..restore();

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

  Paint _goldLine(double width, double opacity) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = colors.gold.withValues(alpha: opacity);

  static double _eased(double share) =>
      Curves.easeInOut.transform(share.clamp(0, 1));

  @override
  bool shouldRepaint(LotusPainter old) => true;
}
