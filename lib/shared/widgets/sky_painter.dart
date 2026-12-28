import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the window: an arch open to the sky, with lamps on its sill.
class SkyPainter extends CustomPainter {
  const new({required this.sky, required this.flames});

  /// The units every position below is written in.
  static const drawing = Size(340, 356);

  static const sunRadius = 21.0;

  static const _sillTop = 317.0;
  static const _lampGap = 38.0;
  static const _lampScale = 1.35;

  static const _starColor = Color(0xFFF3ECD4);
  static const _flameColor = Color(0xFFFFD36B);
  static const _unlitBowl = Color(0xFF2A1220);

  static const _stars = [
    (Offset(112, 96), 1.3),
    (Offset(140, 72), 1.0),
    (Offset(238, 104), 1.2),
    (Offset(66, 172), 1.0),
    (Offset(272, 182), 1.3),
    (Offset(118, 200), 1.0),
    (Offset(214, 212), 1.0),
  ];

  @visibleForTesting
  static final arch = Path()
    ..moveTo(34, 344)
    ..lineTo(34, 170)
    ..quadraticBezierTo(34, 146, 52, 142)
    ..quadraticBezierTo(50, 112, 78, 106)
    ..quadraticBezierTo(80, 76, 112, 74)
    ..quadraticBezierTo(122, 46, 150, 48)
    ..quadraticBezierTo(162, 44, 170, 24)
    ..quadraticBezierTo(178, 44, 190, 48)
    ..quadraticBezierTo(218, 46, 228, 74)
    ..quadraticBezierTo(260, 76, 262, 106)
    ..quadraticBezierTo(290, 112, 288, 142)
    ..quadraticBezierTo(306, 146, 306, 170)
    ..lineTo(306, 344)
    ..close();

  /// From the farthest to the nearest.
  @visibleForTesting
  static final hills = [
    Path()
      ..moveTo(0, 262)
      ..quadraticBezierTo(60, 220, 118, 250)
      ..quadraticBezierTo(176, 280, 232, 234)
      ..quadraticBezierTo(288, 188, 340, 256)
      ..lineTo(340, 356)
      ..lineTo(0, 356)
      ..close(),
    Path()
      ..moveTo(0, 292)
      ..quadraticBezierTo(80, 258, 160, 284)
      ..quadraticBezierTo(240, 310, 340, 276)
      ..lineTo(340, 356)
      ..lineTo(0, 356)
      ..close(),
    Path()
      ..moveTo(0, 318)
      ..quadraticBezierTo(100, 300, 190, 314)
      ..quadraticBezierTo(280, 328, 340, 306)
      ..lineTo(340, 356)
      ..lineTo(0, 356)
      ..close(),
  ];

  final Sky sky;

  /// The size of each lamp's flame, where 0 is unlit and 1 is full.
  final List<double> flames;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = sky.colors;
    canvas
      ..save()
      ..scale(size.width / drawing.width)
      ..save()
      ..clipPath(arch);
    _paintView(canvas);
    canvas
      ..restore()
      ..drawPath(arch, _outline(colors.gold, 1.8));
    _paintLamps(canvas);
    canvas.restore();
  }

  void _paintView(Canvas canvas) {
    final colors = sky.colors;
    final whole = Offset.zero & drawing;
    canvas.drawRect(
      whole,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.skyTop, colors.skyBottom],
        ).createShader(whole),
    );
    if (sky.starOpacity > 0) {
      final paint = Paint()
        ..color = _starColor.withValues(alpha: sky.starOpacity);
      for (final (center, radius) in _stars) {
        canvas.drawCircle(center, radius, paint);
      }
    }
    canvas.drawCircle(sky.sunAt, sunRadius, Paint()..color = colors.sun);
    for (final (i, hill) in hills.indexed) {
      canvas.drawPath(hill, Paint()..color = colors.hills[i]);
    }
  }

  void _paintLamps(Canvas canvas) {
    final colors = sky.colors;
    final first = drawing.width / 2 - (flames.length - 1) * _lampGap / 2;
    for (final (i, flame) in flames.indexed) {
      canvas
        ..save()
        ..translate(first + i * _lampGap - 11, _sillTop)
        ..scale(_lampScale);
      if (flame > 0) {
        const base = LampShape.flameBase;
        canvas
          ..save()
          ..translate(base.dx, base.dy)
          ..scale(flame)
          ..translate(-base.dx, -base.dy)
          ..drawPath(LampShape.flame, Paint()..color = _flameColor)
          ..restore();
      }
      canvas
        ..drawPath(
          LampShape.bowl,
          Paint()..color = flame > 0 ? colors.clay : _unlitBowl,
        )
        ..drawPath(LampShape.bowl, _outline(colors.gold, 1))
        ..restore();
    }
  }

  static Paint _outline(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  bool shouldRepaint(SkyPainter old) =>
      sky != old.sky || !listEquals(flames, old.flames);
}
