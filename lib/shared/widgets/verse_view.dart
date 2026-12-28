import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/urdu_lines.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:material_ui/material_ui.dart';

/// A verse in its own scripts, with its meaning and its poet.
class VerseView extends StatelessWidget {
  const new({required this.verse, super.key});

  /// About 34 letters, so the meaning stays easy to read on a wide screen.
  static const _meaningWidth = 300.0;

  static const _hindi = Locale('hi');

  final Verse verse;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final hasUrdu = verse.urdu.isNotEmpty;
    final poet = verse.poet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasUrdu) ...[
          UrduLines(lines: verse.urdu),
          const SizedBox(height: 14),
        ],
        for (final line in verse.hindi)
          Text(
            line,
            style: hasUrdu ? text.verseHindiBelow : text.verseHindi,
            locale: _hindi,
          ),
        const SizedBox(height: 20),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.textScalerOf(context).scale(_meaningWidth),
            ),
            child: Text(verse.meaning),
          ),
        ),
        const SizedBox(height: 28),
        WholeWords(
          poet.name,
          style: text.section.copyWith(fontSize: 20, height: 1.3),
        ),
        Text(
          '${poet.years}. ${poet.note}',
          style: TextStyle(color: context.colors.soft),
        ),
      ],
    );
  }
}
