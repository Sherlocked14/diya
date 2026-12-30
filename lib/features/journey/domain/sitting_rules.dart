import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';

/// The time kept on [day], or only that with the lamp [targetId].
///
/// A lamp that a new plan has removed still counts for its day.
Duration timeKept(
  Iterable<Sitting> sittings, {
  required int day,
  required DateTime now,
  String? targetId,
}) => sittings
    .where((sitting) => sitting.day == day)
    .where((sitting) => targetId == null || sitting.targetId == targetId)
    .fold(Duration.zero, (sum, sitting) => sum + sitting.timeAt(now));

/// The hours to close a day with after the time [kept] on it: the nearest, but
/// never none.
int hoursOf(Duration kept) =>
    ((kept.inMinutes + 30) ~/ 60).clamp(1, CloseDay.maxHours);

/// The latest sitting with the lamp [targetId] on [day]. The [sittings] are in
/// the order they were begun.
Sitting? lastSitting(
  Iterable<Sitting> sittings, {
  required int day,
  required String targetId,
}) => sittings
    .where((sitting) => sitting.day == day && sitting.targetId == targetId)
    .lastOrNull;

/// The one that runs at [now]. There is never more than one.
Sitting? runningSitting(Iterable<Sitting> sittings, DateTime now) =>
    sittings.where((sitting) => sitting.isRunningAt(now)).firstOrNull;
