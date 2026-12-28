import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// The day's targets, each a lamp to tap.
class TargetList extends StatelessWidget {
  const new({
    required this.targets,
    required this.lit,
    required this.onToggle,
    super.key,
  });

  final List<PlanTarget> targets;

  /// Whether each of [targets] is lit.
  final List<bool> lit;

  final ValueChanged<PlanTarget> onToggle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, target) in targets.indexed)
        _TargetRow(
          key: ValueKey(target.id),
          text: target.text,
          isLit: lit[i],
          onPressed: () => onToggle(target),
        ),
    ],
  );
}

class _TargetRow extends StatelessWidget {
  const new({
    required this.text,
    required this.isLit,
    required this.onPressed,
    super.key,
  });

  final String text;
  final bool isLit;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onPressed: onPressed,
      child: Semantics(
        toggled: isLit,
        child: Row(
          children: [
            // The bowl fills only the foot of the drawing, so it is raised to
            // stand level with the text.
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Lamp(isLit: isLit),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text(
                text,
                style: context.text.target.copyWith(
                  color: isLit ? colors.soft : colors.cream,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
