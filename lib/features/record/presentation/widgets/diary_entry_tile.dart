import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/record/presentation/cubits/record_entry.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:material_ui/material_ui.dart';

/// One closed day, which leads to its verse.
class DiaryEntryTile extends StatelessWidget {
  const new({required this.entry, required this.onPressed, super.key});

  final RecordEntry entry;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RecordEntry(:day, :title, :line) = entry;
    final hours = counted(entry.hours, 'hour');
    final colors = context.colors;
    final body = context.text.body;
    return Pressable(
      onPressed: onPressed,
      child: Semantics(
        label: [
          'Day $day. $title. $hours.',
          if (line.isNotEmpty) line,
        ].join(' '),
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.line)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s + Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: Space.s,
                  children: [
                    WholeWords(
                      title,
                      style: body.copyWith(fontWeight: FontWeight.w500),
                    ),
                    Text(hours, style: body.copyWith(color: colors.soft)),
                  ],
                ),
                if (line.isNotEmpty) Text(line, style: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
