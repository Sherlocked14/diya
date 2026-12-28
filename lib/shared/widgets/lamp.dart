import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/lamp_shape.dart';
import 'package:material_ui/material_ui.dart';

/// A small lamp beside a line of text. The row it stands in tells a screen
/// reader whether it is lit.
class Lamp extends StatelessWidget {
  const new({required this.isLit, super.key});

  final bool isLit;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: LampShape.size,
      painter: _LampPainter(isLit: isLit, colors: context.colors),
    ),
  );
}

class _LampPainter extends CustomPainter {
  const new({required this.isLit, required this.colors});

  final bool isLit;
  final DiyaColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (isLit) {
      canvas
        ..drawPath(LampShape.flame, Paint()..color = colors.gold)
        ..drawPath(LampShape.bowl, Paint()..color = colors.clay);
    }
    canvas.drawPath(
      LampShape.bowl,
      Paint()
        ..color = colors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_LampPainter old) =>
      isLit != old.isLit || colors != old.colors;
}
