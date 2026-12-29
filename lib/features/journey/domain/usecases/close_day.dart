import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';

/// Closes the open day, keeping a copy of it as the plan has it now.
class CloseDay {
  const new(this._plans, this._journey);

  static const maxHours = 16;

  /// The most code points the line can have, which is how the database counts.
  static const maxLine = 120;

  final PlanRepository _plans;
  final JourneyRepository _journey;

  /// Closes [day], the one its owner was looking at. A late second tap then
  /// never closes the day after it.
  Future<Result<void>> call({
    required int day,
    required int hours,
    required String line,
  }) async {
    if (hours < 0 || hours > maxHours) {
      return Err('$hours hours is not from 0 to $maxHours.');
    }
    try {
      final progress = await _journey.watch().first;
      if (progress == null) return const Err('The journey has not begun.');
      if (progress.closedOn.containsKey(day)) return const Ok(null);

      final plan = await _plans.watch().first;
      final today = AppDate.of(clock.now());
      final status = statusOf(
        progress,
        totalDays: plan.days.length,
        today: today,
      );
      if (!status.isOpen(day)) return Err('Day $day is not open.');
      await _journey.close(
        day: plan.day(day),
        hours: hours,
        line: line.trim(),
        on: today,
      );
      return const Ok(null);
    } on Object catch (error) {
      // Whatever storage throws, the owner can only try again.
      return Err('Day $day was not closed. $error');
    }
  }
}
