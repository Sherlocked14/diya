import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';

/// Begins the journey today, counting the days before the chosen one as
/// finished.
class StartJourney {
  const new(this._journey);

  static const _lastDay = 23;

  final JourneyRepository _journey;

  Future<Result<void>> call(int firstDay) async {
    if (firstDay < 1 || firstDay > _lastDay) {
      return Err('Day $firstDay is not from 1 to $_lastDay.');
    }
    try {
      await _journey.start(firstDay: firstDay, on: AppDate.of(clock.now()));
      return const Ok(null);
    } on Object catch (error) {
      // Whatever storage throws, the owner can only try again.
      return Err('The journey was not saved. $error');
    }
  }
}
