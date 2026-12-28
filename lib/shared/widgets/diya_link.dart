import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/resolved_text_style.dart';
import 'package:material_ui/material_ui.dart';

/// A quieter action, shown as underlined text.
class DiyaLink extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.lineColor,
    super.key,
  });

  final String label;

  /// Null when the link is disabled.
  final VoidCallback? onPressed;

  /// The colour of the underline, or null for the colour of the text.
  final Color? lineColor;

  @override
  Widget build(BuildContext context) {
    final style = context.text.body.resolvedIn(context);
    return Pressable(
      onPressed: onPressed,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: CustomPaint(
          painter: _UnderlinePainter(
            text: TextSpan(text: label, style: style),
            color: lineColor ?? style.color!,
            direction: Directionality.of(context),
            scaler: MediaQuery.textScalerOf(context),
          ),
          child: Text(label, style: style),
        ),
      ),
    );
  }
}

/// Underlines text further down than a font's own underline, clear of the
/// letters that hang below the line.
class _UnderlinePainter extends CustomPainter {
  const new({
    required this.text,
    required this.color,
    required this.direction,
    required this.scaler,
  });

  static const _gap = 4.5;

  final TextSpan text;
  final Color color;
  final TextDirection direction;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: text,
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (final line in painter.computeLineMetrics()) {
      final y = line.baseline + _gap;
      canvas.drawLine(
        Offset(line.left, y),
        Offset(line.left + line.width, y),
        paint,
      );
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) =>
      text != old.text ||
      color != old.color ||
      direction != old.direction ||
      scaler != old.scaler;
}
