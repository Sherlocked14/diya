import 'package:diya/core/result/result.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';

/// Opens the last closed day again, with all that was recorded in it.
class ReopenDay {
  const new(this._journey);

  final JourneyRepository _journey;

  Future<Result<void>> call(int day) async {
    try {
      final progress = await _journey.watch().first;
      if (progress == null || !canReopen(day, progress)) {
        return Err('Day $day cannot be reopened.');
      }
      await _journey.reopen(day);
      return const Ok(null);
    } on Object catch (error) {
      // Whatever storage throws, the owner can only try again.
      return Err('Day $day was not reopened. $error');
    }
  }
}
