import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_times_cubit.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:diya/shared/wording/time_sat.dart';
import 'package:material_ui/material_ui.dart';

/// The day's targets, each a lamp to tap with a way to sit with it.
class TargetList extends StatelessWidget {
  const new({
    required this.targets,
    required this.lit,
    required this.times,
    required this.onToggle,
    required this.onSit,
    super.key,
  });

  final List<PlanTarget> targets;

  /// Whether each of [targets] is lit.
  final List<bool> lit;

  /// The time of each target that has any, by its id.
  final Map<String, LampTime> times;

  final ValueChanged<PlanTarget> onToggle;
  final ValueChanged<PlanTarget> onSit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, target) in targets.indexed)
        Row(
          key: ValueKey(target.id),
          children: [
            Expanded(
              child: _LampButton(
                text: target.text,
                isLit: lit[i],
                onPressed: () => onToggle(target),
              ),
            ),
            const SizedBox(width: Space.s),
            _TimeButton(
              text: target.text,
              time: times[target.id],
              onPressed: () => onSit(target),
            ),
          ],
        ),
    ],
  );
}

class _LampButton extends StatelessWidget {
  const new({required this.text, required this.isLit, required this.onPressed});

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
              child: WholeWords(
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

/// Leads to the lotus of a lamp, and says how long it still takes or how much
/// time the lamp has had.
class _TimeButton extends StatelessWidget {
  const new({required this.text, required this.time, required this.onPressed});

  /// The lamp keeps most of the row.
  static const _maxWidth = 96.0;

  final String text;
  final LampTime? time;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final (shown, spoken) = switch (time) {
      null => ('Sit', 'Sit with $text'),
      (:final minutes, isLeft: true) => (
        '${timeSat(minutes)} left',
        '$text, ${counted(minutes, 'minute')} left',
      ),
      (:final minutes, isLeft: false) => (
        timeSat(minutes),
        '$text, ${counted(minutes, 'minute')} kept',
      ),
    };
    return Pressable(
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            shown,
            semanticsLabel: spoken,
            textAlign: TextAlign.end,
            style: context.text.small.copyWith(color: context.colors.gold),
          ),
        ),
      ),
    );
  }
}
