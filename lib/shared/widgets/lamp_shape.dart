import 'package:material_ui/material_ui.dart';

/// The outline of one lamp, on a canvas of 16 by 21.
abstract final class LampShape {
  static const size = Size(16, 21);

  static const flameColor = Color(0xFFFFD36B);

  /// The foot of the flame, which it grows from.
  static const flameBase = Offset(8, 11);

  static final flame = Path()
    ..moveTo(8, 1)
    ..cubicTo(11, 5, 11.5, 7.5, 8, 11)
    ..cubicTo(4.5, 7.5, 5, 5, 8, 1)
    ..close();

  static final bowl = Path()
    ..moveTo(1, 12.5)
    ..lineTo(15, 12.5)
    ..cubicTo(14, 17.5, 11, 19, 8, 19)
    ..cubicTo(5, 19, 2, 17.5, 1, 12.5)
    ..close();
}
