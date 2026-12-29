import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// One goal, with a lamp to tick. Holding it removes it.
class GoalTile extends StatelessWidget {
  const new({
    required this.goal,
    required this.isTicked,
    required this.onToggle,
    required this.onRemove,
    super.key,
  });

  static const _remove = CustomSemanticsAction(label: 'Remove goal');

  final Goal goal;
  final bool isTicked;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onToggle,
    onLongPress: onRemove,
    child: Semantics(
      toggled: isTicked,
      customSemanticsActions: {_remove: onRemove},
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          children: [
            // The bowl fills only the foot of the drawing, so it is raised to
            // stand level with the text.
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Lamp(isLit: isTicked),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: goal.text,
                  children: [
                    if (goal.repeat == GoalRepeat.daily)
                      TextSpan(
                        text: ', every day',
                        style: TextStyle(color: context.colors.soft),
                      ),
                  ],
                ),
                style: context.text.body,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
