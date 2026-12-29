import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:material_ui/material_ui.dart';

/// Says that a goal was removed, below the scrolling part of the page.
class GoalRemoved extends StatelessWidget {
  const new({required this.onUndo, super.key});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => ContentWidth(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text('Goal removed.', style: context.text.body),
            ),
          ),
          const SizedBox(width: Space.m),
          DiyaLink(
            label: 'Undo',
            onPressed: onUndo,
            lineColor: context.colors.gold,
          ),
        ],
      ),
    ),
  );
}
