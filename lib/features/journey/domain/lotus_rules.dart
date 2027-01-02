import 'package:diya/features/journey/domain/entities/lotus.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';

/// The lotuses that [sittings] have left by [now], in the order both were
/// begun. Going on after a pause is the same lotus, which keeps its place.
List<Lotus> lotusesOf(Iterable<Sitting> sittings, DateTime now) {
  final lotuses = <Lotus>[];
  for (final sitting in sittings) {
    // In its first minute it can still be undone, and would be gone again.
    if (!sitting.countsAt(now)) continue;
    final lotus = Lotus(
      day: sitting.day,
      targetId: sitting.targetId,
      length: sitting.length,
      kept: sitting.progressAt(now),
    );
    final before = sitting.before == Duration.zero
        ? -1
        : lotuses.lastIndexWhere(
            (other) =>
                other.day == lotus.day && other.targetId == lotus.targetId,
          );
    before < 0 ? lotuses.add(lotus) : lotuses[before] = lotus;
  }
  return lotuses;
}
