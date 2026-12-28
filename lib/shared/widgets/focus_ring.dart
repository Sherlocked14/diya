import 'package:diya/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Shows which control the keyboard is on, just outside its edge.
class FocusRing extends StatelessWidget {
  const new({
    required this.isVisible,
    required this.child,
    this.radius = 4,
    super.key,
  });

  final bool isVisible;

  /// The corners of [child].
  final double radius;

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: isVisible
          ? Border.all(
              color: context.colors.cream,
              width: 2,
              // Leaves a gap of 3 between the control and the ring.
              strokeAlign: 4,
            )
          : null,
    ),
    child: child,
  );
}
