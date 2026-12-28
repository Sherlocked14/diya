import 'package:diya/features/plan/domain/entities/plan.dart';

abstract interface class PlanRepository {
  /// The current plan at once, if one is loaded, then every later one.
  Stream<Plan> watch();

  /// Reads the plan that ships with the app.
  Future<void> load();

  /// Looks for a newer plan.
  Future<void> refresh();
}
