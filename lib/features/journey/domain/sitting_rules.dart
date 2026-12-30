import 'package:diya/features/journey/domain/entities/sitting.dart';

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
