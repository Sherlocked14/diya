import 'package:diya/core/result/result.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';

/// Turns a day of the plan into text that can be stored, and back.
abstract interface class PlanDayCodec {
  String encode(PlanDay day);

  /// Never throws, because stored text may be damaged.
  Result<PlanDay> decode(String text);
}
