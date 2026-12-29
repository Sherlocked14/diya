import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/journey_row.dart';
import 'package:diya/shared/widgets/save_failed.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:material_ui/material_ui.dart';

/// A closed day with its verse, and the way on from it.
class RestingView extends StatelessWidget {
  const new({
    required this.day,
    required this.status,
    required this.action,
    required this.onAction,
    this.hint,
    this.hasFailed = false,
    this.failures = 0,
    super.key,
  });

  final PlanDay day;
  final JourneyStatus status;

  /// What the button says.
  final String action;

  /// Null while the button waits.
  final VoidCallback? onAction;

  /// What happens if the button is left alone.
  final String? hint;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  Widget build(BuildContext context) {
    final soft = context.text.body.copyWith(color: context.colors.soft);
    return CentredPage(
      footer: hasFailed ? SaveFailed(failures: failures) : null,
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${day.title} is closed.', style: soft),
              const SizedBox(height: Space.xs),
              JourneyRow(
                position: status.position,
                total: status.totalDays,
                positionClosed: true,
              ),
              const SizedBox(height: Space.xl),
              VerseView(verse: day.verse),
              const SizedBox(height: Space.xl),
              DiyaButton(label: action, onPressed: onAction),
              if (hint case final hint?) ...[
                const SizedBox(height: Space.s),
                Text(hint, style: soft),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
