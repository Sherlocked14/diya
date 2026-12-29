import 'package:diya/features/plan/domain/entities/plan.dart';

abstract interface class PlanRepository {
  /// The current plan at once, if one is loaded, then every later one.
  Stream<Plan> watch();

  /// Reads the newest plan on the phone: the one that ships with the app, or
  /// one that was downloaded since.
  Future<void> load();

  /// Looks for a newer plan on the network, and uses it from now on. Never
  /// throws, and does nothing before a plan is loaded or while it is already
  /// looking.
  Future<void> refresh();
}
