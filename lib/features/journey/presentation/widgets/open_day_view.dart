import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/journey/presentation/drift_label.dart';
import 'package:diya/features/journey/presentation/widgets/target_list.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/journey_row.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The day that is open: its window, its lamps and the ways on from it.
class OpenDayView extends StatelessWidget {
  const new({
    required this.state,
    required this.prahar,
    required this.onToggle,
    required this.onOpenDay,
    required this.onOpenVerse,
    required this.onCloseDay,
    super.key,
  });

  final TodayOpen state;
  final Prahar prahar;
  final ValueChanged<PlanTarget> onToggle;
  final VoidCallback onOpenDay;
  final VoidCallback onOpenVerse;
  final VoidCallback onCloseDay;

  @override
  Widget build(BuildContext context) {
    final TodayOpen(:day, :lit, :status, :hasFailed) = state;
    final gold = context.colors.gold;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkyWindow(prahar: prahar, title: day.title, lamps: lit),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.xl,
                      Space.xs,
                      Space.xl,
                      Space.s,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Standing(status),
                        const SizedBox(height: Space.xs),
                        JourneyRow(
                          position: status.position,
                          total: status.totalDays,
                          positionClosed: false,
                        ),
                        const SizedBox(height: Space.s),
                        TargetList(
                          targets: day.targets,
                          lit: lit,
                          onToggle: onToggle,
                        ),
                        const SizedBox(height: Space.s),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: Space.m,
                          children: [
                            DiyaLink(
                              label: 'Open the day’s page',
                              onPressed: onOpenDay,
                              lineColor: gold,
                            ),
                            DiyaLink(
                              label: 'Close the day',
                              onPressed: onCloseDay,
                              lineColor: gold,
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s),
                        _VerseLine(day.verse, onPressed: onOpenVerse),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (hasFailed) const _SaveFailed(),
      ],
    );
  }
}

/// Which day it is, and how the journey stands against the calendar.
class _Standing extends StatelessWidget {
  const new(this.status);

  static final _dayAndMonth = DateFormat('d MMMM', 'en_US');

  final JourneyStatus status;

  @override
  Widget build(BuildContext context) {
    final small = context.text.small;
    final JourneyStatus(:position, :totalDays, :drift, :finishDate) = status;
    // In UTC, where no midnight is skipped by a clock change.
    final end = _dayAndMonth.format(
      DateTime.utc(finishDate.year, finishDate.month, finishDate.day),
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: Space.m,
      children: [
        Text('Day $position of $totalDays', style: small),
        Text(
          '${driftLabel(drift)}, ends $end',
          style: small.copyWith(color: context.colors.soft),
        ),
      ],
    );
  }
}

/// The first line of the verse, which leads to the rest of it.
class _VerseLine extends StatelessWidget {
  const new(this.verse, {required this.onPressed});

  static const _hindi = Locale('hi');

  final Verse verse;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = context.text.small.copyWith(color: context.colors.soft);
    return Pressable(
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(verse.hindi.first, style: style, locale: _hindi),
          Text(verse.poet.name, style: style),
        ],
      ),
    );
  }
}

/// Stands below the scrolling part, so it is in sight from every lamp and
/// moves none of them.
class _SaveFailed extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => ContentWidth(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xl,
        vertical: Space.s,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          liveRegion: true,
          child: Text(
            'That could not be saved. Try again.',
            style: context.text.body,
          ),
        ),
      ),
    ),
  );
}
