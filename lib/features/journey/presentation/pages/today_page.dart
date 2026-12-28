import 'dart:async';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/journey/presentation/widgets/open_day_view.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/journey_row.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The first tab: what today asks for.
class TodayPage extends StatelessWidget {
  const new({
    required this.onOpenDay,
    required this.onOpenVerse,
    required this.onCloseDay,
    super.key,
  });

  /// Told the number of the day to open.
  final ValueChanged<int> onOpenDay;

  /// Told the number of the day whose verse to open.
  final ValueChanged<int> onOpenVerse;

  final VoidCallback onCloseDay;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TodayCubit>();
    return BlocBuilder<TodayCubit, TodayState>(
      builder: (context, state) => switch (state) {
        TodayLoading() => const Scaffold(),
        TodayFailed() => _Unreadable(onRetry: cubit.retry),
        TodayOpen(:final day) => Scaffold(
          body: SafeArea(
            child: OpenDayView(
              state: state,
              prahar: context.select<MomentCubit, Prahar>(
                (moment) => moment.state.prahar,
              ),
              onToggle: (target) {
                if (!cubit.toggleTarget(target)) return;
                unawaited(HapticFeedback.lightImpact());
              },
              onOpenDay: () => onOpenDay(day.number),
              onOpenVerse: () => onOpenVerse(day.number),
              onCloseDay: onCloseDay,
            ),
          ),
        ),
        TodayResting(:final day, :final status) ||
        TodayComplete(:final day, :final status) => _ClosedDay(day, status),
      },
    );
  }
}

class _Unreadable extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => CentredPage(
    children: [
      ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your progress could not be read. Nothing has been changed.',
              style: context.text.body,
            ),
            const SizedBox(height: Space.xl),
            DiyaButton(label: 'Try again', onPressed: onRetry),
          ],
        ),
      ),
    ],
  );
}

/// A plain look at a closed day, until the resting screen is built.
class _ClosedDay extends StatelessWidget {
  const new(this.day, this.status);

  final PlanDay day;
  final JourneyStatus status;

  @override
  Widget build(BuildContext context) => CentredPage(
    children: [
      ContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${day.title} is closed.',
              style: context.text.body.copyWith(color: context.colors.soft),
            ),
            const SizedBox(height: Space.xs),
            JourneyRow(
              position: status.position,
              total: status.totalDays,
              positionClosed: true,
            ),
            const SizedBox(height: Space.xl),
            VerseView(verse: day.verse),
          ],
        ),
      ),
    ],
  );
}
