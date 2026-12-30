import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/features/journey/presentation/widgets/lake_frame.dart';
import 'package:diya/features/journey/presentation/widgets/lamp_light.dart';
import 'package:diya/shared/widgets/hills.dart';
import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Draws what lies behind the lotus: the sky with its sun or moon, the hills,
/// the water, and lamps afloat far out.
class LakePainter extends CustomPainter {
  const new({required this.sky, required this.openness, required this.seconds})
    : super(repaint: seconds);

  final Sky sky;

  /// How far the lotus is open, which is also how far the sun has come.
  final ValueGetter<double> openness;

  /// The slow clock that everything drifts by.
  final ValueListenable<double> seconds;

  static const double _horizon = LakeFrame.horizon;

  /// The line in the drawing of the hills that lies on the horizon.
  static const double _shore = 326;
  static const double _hillHeight = 390 / Hills.width;

  static const _lamps = [
    (Offset(62, 474), 0.55),
    (Offset(118, 458), 0.4),
    (Offset(336, 468), 0.5),
  ];

  /// Where each star is, as shares of the sky, its size and its own rhythm.
  static final List<(Offset, double, double)> _stars = () {
    final random = Random(23);
    return [
      for (var i = 0; i < 46; i++)
        (
          Offset(random.nextDouble(), random.nextDouble() * 0.72),
          0.6 + random.nextDouble() * 0.9,
          random.nextDouble(),
        ),
    ];
  }();

  DiyaColors get _colors => sky.colors;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = LakeFrame.of(size);
    frame.draw(canvas, () => _paintLake(canvas, frame.view, seconds.value));
  }

  void _paintLake(Canvas canvas, Rect view, double t) {
    final sun = _sunAt(view, openness());
    final haze = Color.lerp(_colors.skyBottom, _colors.cream, 0.35)!;
    canvas
      ..save()
      ..clipRect(view);
    _paintSky(canvas, view, sun, t);
    _paintMist(canvas, view, _horizon - 8, t, haze, 0.2);
    _paintWater(canvas, view, sun.dx, t);
    for (final (i, (at, scale)) in _lamps.indexed) {
      final drift = Offset(5 * sin(t * 0.16 + i * 2), 1.2 * sin(t * 0.8 + i));
      _paintLamp(canvas, at + drift, scale, t + i);
    }
    _paintMist(canvas, view, _horizon + 20, t * 0.8 + 40, haze, 0.1);
    canvas.restore();
  }

  /// The sun rises at one side and sets at the other, always above the hills.
  static Offset _sunAt(Rect view, double progress) {
    final height = _horizon - view.top;
    final low = 100 + 0.19 * height;
    final high = 101 + 0.4 * height;
    return Offset(
      view.left + view.width * lerpDouble(0.215, 0.785, progress)!,
      _horizon - lerpDouble(low, high, sin(pi * progress))!,
    );
  }

  void _paintSky(Canvas canvas, Rect view, Offset sun, double t) {
    final area = Rect.fromLTRB(view.left, view.top, view.right, _horizon + 2);
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_colors.skyTop, _colors.skyBottom],
        ).createShader(area),
    );
    if (sky.starOpacity > 0) _paintStars(canvas, area, t);
    paintGlow(canvas, sun, 120, _colors.sun, 0.3);
    canvas.drawCircle(sun, 25, Paint()..color = _colors.sun);
    _paintHills(canvas, view);
  }

  void _paintStars(Canvas canvas, Rect area, double t) {
    for (final (at, radius, rhythm) in _stars) {
      final twinkle = 0.55 + rhythm * 0.2;
      final light = twinkle + 0.25 * sin(t * (0.4 + rhythm) + rhythm * 2 * pi);
      canvas.drawCircle(
        area.topLeft + Offset(at.dx * area.width, at.dy * area.height),
        radius,
        Paint()
          ..color = Sky.starColor.withValues(alpha: sky.starOpacity * light),
      );
    }
  }

  void _paintHills(Canvas canvas, Rect view) {
    final mist = _colors.skyBottom;
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(view.left, view.top, view.right, _horizon + 2))
      ..translate(view.left, _horizon - _shore * _hillHeight)
      ..scale(view.width / Hills.width, _hillHeight);
    for (final (i, hill) in Hills.shapes.indexed) {
      canvas.drawPath(hill, Paint()..color = _colors.hills[i]);
      // Mist lies at the foot of all but the nearest.
      if (i == Hills.shapes.length - 1) continue;
      canvas.drawPath(
        hill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              mist.withValues(alpha: 0),
              mist.withValues(alpha: 0.5),
              mist.withValues(alpha: 0),
            ],
            stops: const [0, 0.69, 1],
          ).createShader(Rect.fromLTWH(0, 250.0 + i * 34, Hills.width, 90)),
      );
    }
    canvas.restore();
  }

  void _paintWater(Canvas canvas, Rect view, double sunX, double t) {
    final area = Rect.fromLTRB(
      view.left,
      _horizon,
      view.right,
      view.bottom + 1,
    );
    Color towardsWall(double share) =>
        Color.lerp(_colors.skyBottom, _colors.wall, share)!;
    canvas
      ..drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // It ends on the wall, where the words begin.
            colors: [towardsWall(0.5), towardsWall(0.84), _colors.wall],
            stops: const [0, 0.43, 0.94],
          ).createShader(area),
      )
      ..save()
      ..clipRect(area)
      ..translate(view.left, _horizon + _shore * _hillHeight * 0.42)
      ..scale(view.width / Hills.width, -_hillHeight * 0.42)
      ..drawPath(
        Hills.shapes.last,
        Paint()..color = _colors.hills.last.withValues(alpha: 0.5),
      )
      ..restore();
    _paintGlitter(canvas, sunX, t);
  }

  /// The path of light under the sun.
  void _paintGlitter(Canvas canvas, double sunX, double t) {
    const lines = 24;
    for (var i = 0; i < lines; i++) {
      final width = (26 + 18 * sin(t * 0.9 + i * 1.7)) * (1 - i / 30);
      canvas.drawRect(
        Rect.fromLTWH(
          sunX - width / 2 + 4 * sin(t * 0.7 + i),
          _horizon + 5 + i * i * 0.42 + i * 2.2,
          width,
          1.3,
        ),
        Paint()..color = _colors.sun.withValues(alpha: 0.42 * (1 - i / lines)),
      );
    }
  }

  void _paintMist(
    Canvas canvas,
    Rect view,
    double y,
    double t,
    Color color,
    double opacity,
  ) {
    const reach = 190.0;
    for (var i = 0; i < 4; i++) {
      final x = (i * 150 + t * (4 + i * 1.5)) % (view.width + 2 * reach);
      canvas
        ..save()
        ..translate(view.left + x - reach, y + i * 7 - 10)
        ..scale(1, 0.13);
      paintGlow(canvas, Offset.zero, reach, color, opacity);
      canvas.restore();
    }
  }

  void _paintLamp(Canvas canvas, Offset at, double scale, double t) {
    paintGlow(
      canvas,
      at - Offset(0, 7 * scale),
      26 * scale,
      LampShape.flameColor,
      0.34,
    );
    paintFlame(canvas, at - Offset(0, 6 * scale), scale, t);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..translate(-8, -17)
      ..drawPath(LampShape.bowl, Paint()..color = _colors.clay)
      ..drawPath(
        LampShape.bowl,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _colors.gold,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(LakePainter old) => true;
}
