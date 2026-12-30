import 'package:material_ui/material_ui.dart';

/// Three rows of hills, on a canvas of 340 by 356.
abstract final class Hills {
  static const double width = 340;

  /// From the farthest to the nearest.
  static final shapes = [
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
}
