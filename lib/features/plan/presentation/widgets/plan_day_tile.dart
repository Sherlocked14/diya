import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row_kind.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/day_and_month.dart';
import 'package:material_ui/material_ui.dart';

/// One day of the plan, which leads to its page.
class PlanDayTile extends StatelessWidget {
  const new({required this.row, required this.onPressed, super.key});

  final PlanRow row;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final PlanRow(:number, :title, :isMilestone, :kind) = row;
    final colors = context.colors;
    final body = context.text.body;
    final isOpen = kind == PlanRowKind.open;
    final note = _note;
    return Pressable(
      onPressed: onPressed,
      child: Semantics(
        label:
            'Day $number. $title. ${isMilestone ? 'Milestone. ' : ''}$_spoken',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: isOpen
                ? Border.symmetric(horizontal: BorderSide(color: colors.gold))
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: isOpen ? Space.m : Space.s),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        // Room for two digits, however large the text is.
                        width: MediaQuery.textScalerOf(context).scale(Space.xl),
                        child: Text(
                          '$number',
                          style: body.copyWith(color: colors.soft),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            WholeWords(
                              title,
                              style: body.copyWith(
                                color: isMilestone ? colors.gold : null,
                              ),
                            ),
                            if (note != null)
                              WholeWords(
                                note,
                                style: context.text.small.copyWith(
                                  color: isOpen ? null : colors.soft,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s),
                Lamp(isLit: kind == PlanRowKind.closed),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// What stands under the title.
  String? get _note => switch (row.kind) {
    PlanRowKind.open => 'Open now',
    PlanRowKind.upcoming => dayAndMonth(row.expected!),
    PlanRowKind.closed when row.unlit.isEmpty => null,
    PlanRowKind.closed =>
      'Left unlit: ${row.unlit.map(_inSentence).join(', ')}',
  };

  /// The same for a screen reader, which cannot see the lamp.
  String get _spoken => switch (row.kind) {
    PlanRowKind.open => '$_note.',
    PlanRowKind.upcoming => 'Expected $_note.',
    PlanRowKind.closed when row.unlit.isEmpty => 'Closed.',
    PlanRowKind.closed => 'Closed. $_note.',
  };

  /// Only the first letter, so that names keep their capitals.
  static String _inSentence(String text) => text.replaceFirstMapped(
    RegExp('^.', unicode: true),
    (first) => first[0]!.toLowerCase(),
  );
}
