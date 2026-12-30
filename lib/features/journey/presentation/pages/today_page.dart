import 'dart:async';

import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_times_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/journey/presentation/widgets/open_day_view.dart';
import 'package:diya/features/journey/presentation/widgets/resting_view.dart';
import 'package:diya/shared/haptics.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The first tab: what today asks for.
class TodayPage extends StatelessWidget {
  const new({
    required this.onOpenDay,
    required this.onOpenVerse,
    required this.onSit,
    required this.onCloseDay,
    required this.onOpenRecord,
    super.key,
  });

  /// Told the number of the day to open.
  final ValueChanged<int> onOpenDay;

  /// Told the number of the day whose verse to open.
  final ValueChanged<int> onOpenVerse;

  /// Told the day and the lamp to sit with.
  final void Function(int day, String targetId) onSit;

  final VoidCallback onCloseDay;
  final VoidCallback onOpenRecord;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TodayCubit>();
    return BlocBuilder<TodayCubit, TodayState>(
      builder: (context, state) => switch (state) {
        TodayLoading() => const Scaffold(),
        TodayFailed() => UnreadablePage(onRetry: cubit.retry),
        TodayOpen(:final day) => Scaffold(
          body: SafeArea(
            child: OpenDayView(
              state: state,
              prahar: context.select<MomentCubit, Prahar>(
                (moment) => moment.state.prahar,
              ),
              times: context.watch<SittingTimesCubit>().state,
              onToggle: (target) {
                if (!cubit.toggleTarget(target)) return;
                // The last lamp ends the day's work, so it is felt as more.
                cubit.isEachTargetLit ? Haptics.finished() : Haptics.light();
              },
              onSit: (target) => onSit(day.number, target.id),
              onOpenDay: () => onOpenDay(day.number),
              onOpenVerse: () => onOpenVerse(day.number),
              onCloseDay: onCloseDay,
            ),
          ),
        ),
        TodayResting(:final day, :final status, :final nextTitle) =>
          RestingView(
            day: day,
            status: status,
            action: 'Begin $nextTitle now',
            onAction: state.isBeginning
                ? null
                : () => unawaited(cubit.beginNext()),
            hint: 'Or rest. It opens by itself in the morning.',
            hasFailed: state.hasFailed,
            failures: state.failures,
          ),
        TodayComplete(:final day, :final status) => RestingView(
          day: day,
          status: status,
          action: 'See the whole record',
          onAction: onOpenRecord,
        ),
      },
    );
  }
}
