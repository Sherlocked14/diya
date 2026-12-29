import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/whole_words.dart';
import 'package:diya/shared/wording/counted.dart';
import 'package:diya/shared/wording/day_and_month.dart';
import 'package:material_ui/material_ui.dart';

/// Asks whether [backup] may replace everything. Only a clear yes is one.
Future<bool> askToRestore(BuildContext context, Backup backup) async {
  final answer = await showDialog<bool>(
    context: context,
    animationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => _RestoreQuestion(backup),
  );
  return answer ?? false;
}

class _RestoreQuestion extends StatelessWidget {
  const new(this.backup);

  final Backup backup;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    return Dialog(
      backgroundColor: colors.wall,
      insetPadding: const EdgeInsets.all(Space.m),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.line),
        borderRadius: BorderRadius.circular(Space.m),
      ),
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: ContentWidth(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  namesRoute: true,
                  child: WholeWords('Replace everything?', style: text.title),
                ),
                const SizedBox(height: Space.m),
                Text(_content, style: text.body),
                const SizedBox(height: Space.s),
                Text(
                  'Everything on this phone now will be replaced. '
                  'It cannot be brought back.',
                  style: text.body,
                ),
                const SizedBox(height: Space.l),
                DiyaButton(
                  label: 'Keep what I have',
                  onPressed: () => Navigator.pop(context, false),
                ),
                const SizedBox(height: Space.s),
                Align(
                  child: DiyaLink(
                    label: 'Replace everything',
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _content {
    final Backup(:madeOn, :daysClosed, :hours) = backup;
    final made =
        'This backup was made on ${dayAndMonth(madeOn)} ${madeOn.year}.';
    return daysClosed == 0
        ? '$made It has no closed days yet.'
        : '$made It has ${counted(daysClosed, 'closed day')} and '
              '${counted(hours, 'hour')}.';
  }
}
