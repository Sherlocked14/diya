import 'package:diya/features/plan/data/models/plan_model.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';

import 'plan_json.dart';

/// Day [number] of the bundled plan, under another [title] if one is given, and
/// with any other [changes] to its JSON.
PlanDay planDay(
  int number, {
  String? title,
  Map<String, Object?> changes = const {},
}) {
  final day = objects(planJson(), 'days')[number - 1];
  return PlanDayModel.fromJson({...day, 'title': ?title, ...changes})
      .toEntity();
}
