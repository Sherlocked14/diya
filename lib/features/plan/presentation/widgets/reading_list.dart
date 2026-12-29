import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:material_ui/material_ui.dart';

/// What to read before the day's work, each item with a lamp to tick.
class ReadingList extends StatelessWidget {
  const new({
    required this.items,
    required this.read,
    required this.onToggle,
    super.key,
  });

  final List<PlanItem> items;

  /// IDs of the ticked [items].
  final Set<String> read;

  /// Told which item was tapped. Null when the list is read-only.
  final ValueChanged<PlanItem>? onToggle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        switch (onToggle) {
          final onToggle? => Pressable(
            key: ValueKey(item.id),
            onPressed: () => onToggle(item),
            child: Semantics(
              toggled: read.contains(item.id),
              child: _Item(item.text, isRead: read.contains(item.id)),
            ),
          ),
          null => _ClosedItem(
            key: ValueKey(item.id),
            text: item.text,
            isRead: read.contains(item.id),
          ),
        },
    ],
  );
}

/// Says whether it is ticked in words, because a toggle would sound as if it
/// could be tapped.
class _ClosedItem extends StatelessWidget {
  const new({required this.text, required this.isRead, super.key});

  final String text;
  final bool isRead;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      value: isRead ? 'Ticked' : 'Not ticked',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: _Item(text, isRead: isRead, color: context.colors.soft),
      ),
    ),
  );
}

class _Item extends StatelessWidget {
  const new(this.text, {required this.isRead, this.color});

  final String text;
  final bool isRead;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      // The bowl fills only the foot of the drawing, so it is raised to stand
      // level with the text.
      Padding(
        padding: const EdgeInsets.only(bottom: Space.s),
        child: Lamp(isLit: isRead),
      ),
      const SizedBox(width: Space.m),
      Expanded(
        child: WholeWords(
          text,
          style: context.text.body.copyWith(color: color),
        ),
      ),
    ],
  );
}
