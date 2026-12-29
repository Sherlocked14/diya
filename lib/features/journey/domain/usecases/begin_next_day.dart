import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';

/// Opens the next day before its morning, or does nothing unless the journey is
/// resting.
class BeginNextDay {
  const new(this._plans, this._journey);

  final PlanRepository _plans;
  final JourneyRepository _journey;

  Future<Result<void>> call() async {
    try {
      final progress = await _journey.watch().first;
      if (progress == null) return const Ok(null);
      final plan = await _plans.watch().first;
      final status = statusOf(
        progress,
        totalDays: plan.days.length,
        today: AppDate.of(clock.now()),
      );
      if (status.isResting) await _journey.beginEarly(status.position + 1);
      return const Ok(null);
    } on Object catch (error) {
      // Whatever storage throws, the owner can only try again.
      return Err('The next day was not begun. $error');
    }
  }
}
