import 'dart:math';

import 'package:diya/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// One dot for each day, filled once the day is closed.
class JourneyRow extends StatelessWidget {
  const new({
    required this.position,
    required this.total,
    required this.positionClosed,
    super.key,
  });

  /// The number of the current day, from 1.
  final int position;

  final int total;

  /// Whether the current day is closed too. Every day before it is.
  final bool positionClosed;

  @override
  Widget build(BuildContext context) {
    final closed = positionClosed ? position : position - 1;
    return Semantics(
      label: '$closed of $total days closed',
      child: CustomPaint(
        size: const Size(double.infinity, 12),
        painter: _JourneyPainter(
          position: position,
          total: total,
          closed: closed,
          color: context.colors.gold,
        ),
      ),
    );
  }
}

class _JourneyPainter extends CustomPainter {
  const new({
    required this.position,
    required this.total,
    required this.closed,
    required this.color,
  });

  final int position;
  final int total;
  final int closed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The design is 312 wide. A narrower row gets smaller dots, not crowded
    // ones, and the room at both ends fits the larger dot.
    final scale = min(1, size.width / 312).toDouble();
    final step = total > 1 ? (size.width - 10.6 * scale) / (total - 1) : 0;
    final fill = Paint()..color = color;

    for (var day = 1; day <= total; day++) {
      final isCurrent = day == position;
      final center = Offset(5 * scale + (day - 1) * step, size.height / 2);
      final radius = (isCurrent ? 4.6 : 3) * scale;
      if (day <= closed) canvas.drawCircle(center, radius, fill);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isCurrent ? 1.6 : 0.8) * scale,
      );
    }
  }

  @override
  bool shouldRepaint(_JourneyPainter old) =>
      position != old.position ||
      total != old.total ||
      closed != old.closed ||
      color != old.color;
}
