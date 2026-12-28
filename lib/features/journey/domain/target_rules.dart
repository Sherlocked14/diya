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
