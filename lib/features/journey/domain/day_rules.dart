import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';

/// Works out where the journey stands from the facts that are stored.
///
/// The plan was begun on [startedOn] at [firstDay] and runs to [totalDays].
/// [closedOn] holds the date each closed day was closed, and [begunEarly] the
/// days opened before their morning.
JourneyStatus evaluateJourney({
  required AppDate startedOn,
  required int firstDay,
  required int totalDays,
  required Map<int, AppDate> closedOn,
  required Set<int> begunEarly,
  required AppDate today,
}) {
  var open = firstDay;
  while (closedOn.containsKey(open)) {
    open++;
  }

  final isComplete = open > totalDays;
  final lastClosedOn = closedOn[open - 1];
  // A date after today means the clock was moved back: stay closed.
  final isResting =
      !isComplete &&
      lastClosedOn != null &&
      !lastClosedOn.isBefore(today) &&
      !begunEarly.contains(open);

  final position = switch ((isComplete, isResting)) {
    (true, _) => totalDays,
    (_, true) => open - 1,
    _ => open,
  };
  // Once the plan is finished, time no longer counts against it.
  final reference = isComplete ? closedOn[totalDays]! : today;
  final calendarDay = firstDay + reference.daysSince(startedOn);

  return JourneyStatus(
    position: position,
    totalDays: totalDays,
    calendarDay: calendarDay,
    drift: calendarDay - position,
    isResting: isResting,
    isComplete: isComplete,
    finishDate: reference.addDays(totalDays - position),
  );
}
