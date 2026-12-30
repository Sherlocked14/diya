import 'dart:math';

import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:material_ui/material_ui.dart';

const _core = Color(0xFFFFF1C4);

/// Light that fades out from [center].
void paintGlow(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
  double opacity,
) {
  final circle = Rect.fromCircle(center: center, radius: radius);
  canvas.drawOval(
    circle,
    Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: opacity * 0.38),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.4, 1],
      ).createShader(circle),
  );
}

/// A flame standing on [foot] that sways with [seconds].
void paintFlame(Canvas canvas, Offset foot, double scale, double seconds) {
  if (scale <= 0) return;
  const base = LampShape.flameBase;
  final flicker = 1 + 0.05 * sin(seconds * 5.1) + 0.03 * sin(seconds * 8.7 + 1);
  canvas
    ..save()
    ..translate(foot.dx, foot.dy)
    ..skew(0.05 * sin(seconds * 1.9), 0)
    ..scale(scale, scale * flicker)
    ..save()
    ..translate(-base.dx, -base.dy)
    ..drawPath(LampShape.flame, Paint()..color = LampShape.flameColor)
    ..restore()
    ..scale(0.5, 0.55)
    ..translate(-base.dx, -base.dy)
    ..drawPath(LampShape.flame, Paint()..color = _core)
    ..restore();
}
