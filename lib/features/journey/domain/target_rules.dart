import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';

/// Whether the lamp of [target] is lit, given what is stored for its [day]: the
/// IDs in [lit] and the reading items in [read].
bool isTargetLit(
  PlanTarget target, {
  required PlanDay day,
  required Set<String> lit,
  required Set<String> read,
}) => target.followsReading
    ? day.reading.every((item) => read.contains(item.id))
    : lit.contains(target.id);

/// Stores what makes the lamp of [target] lit, or puts it out.
Future<void> saveLit(
  JourneyRepository journey,
  PlanTarget target, {
  required PlanDay day,
  required bool isLit,
}) => target.followsReading
    ? journey.setRead(day.number, {
        for (final item in day.reading) item.id,
      }, read: isLit)
    : journey.setLit(day.number, target.id, lit: isLit);
