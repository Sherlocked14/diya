import 'dart:ui' show lerpDouble;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/features/journey/presentation/widgets/lamp_light.dart';
import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:material_ui/material_ui.dart';

const _leaf = Color(0xFF5F8A52);
const _rose = Color(0xFFD98A93);
const _pale = Color(0xFFF7DFD0);
const _deep = Color(0xFF9C4660);

// The angles the petals of each row open to, from the back to the front.
const _outer = [-1.42, 1.42, -1.16, 1.16];
const _middle = [-0.92, 0.92, -0.62, 0.62, -0.31, 0.31, 0.0];
const _inner = [-1.2, 1.2, -0.72, 0.72, -0.26, 0.26];

final _leafShape = Path()
  ..arcTo(Rect.fromCircle(center: Offset.zero, radius: 1), 0.22, 5.84, false)
  ..lineTo(0, 0)
  ..close();

/// Paints a lotus that stands on the origin and is about 200 wide once open.
///
/// Its [openness] goes from 0, a bud, to 1. Each row of petals begins to open
/// once the one behind it is well on its way. A reflection gives less [light].
void paintLotus(
  Canvas canvas,
  DiyaColors colors, {
  required double openness,
  required double seconds,
  double light = 1,
}) {
  final outer = _eased(openness * 1.5);
  final middle = _eased((openness - 0.18) * 1.45);
  final inner = _eased((openness - 0.38) * 1.62);
  final rose = Color.lerp(_rose, colors.skyBottom, 0.12)!;
  final pale = Color.lerp(_pale, colors.skyBottom, 0.06)!;
  final deep = Color.lerp(_deep, colors.wall, 0.2)!;
  final gold = colors.gold;
  double mix(double bud, double open, double k) => lerpDouble(bud, open, k)!;

  for (final angle in _outer) {
    final size = Size(19, mix(80, 86, outer));
    _paintPetal(canvas, size, angle * mix(0.12, 1, outer), deep, rose, gold);
  }
  for (final angle in _middle) {
    final size = Size(21, mix(96, 100, middle));
    _paintPetal(canvas, size, angle * mix(0.14, 1, middle), rose, pale, gold);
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
    seconds,
  );
  final tip = Color.lerp(rose, pale, 0.45)!;
  for (final angle in _inner) {
    final size = Size(mix(20, 17, inner), mix(88, 52, inner));
    _paintPetal(canvas, size, angle * mix(0.13, 1, inner), deep, tip, gold);
  }
}

void _paintPetal(
  Canvas canvas,
  Size size,
  double angle,
  Color from,
  Color to,
  Color gold,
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
    ..drawPath(petal, _line(gold, 0.9, 0.62))
    ..restore();
}

/// Paints a leaf that lies on the water [at] its middle. More [shade] sets it
/// further back.
void paintLeaf(
  Canvas canvas,
  DiyaColors colors,
  Offset at, {
  required double radius,
  required double turn,
  double shade = 0,
}) {
  final green = Color.lerp(_leaf, colors.wall, 0.55)!;
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(radius, radius * 0.3)
    ..rotate(turn)
    ..drawPath(
      _leafShape,
      Paint()..color = Color.lerp(green, colors.wall, shade)!,
    )
    ..drawPath(_leafShape, _line(colors.gold, 1.2 / radius, 0.4))
    ..restore();
}

Paint _line(Color color, double width, double opacity) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color.withValues(alpha: opacity);

double _eased(double share) => Curves.easeInOut.transform(share.clamp(0, 1));
