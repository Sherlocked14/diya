import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';

abstract interface class GoalsRepository {
  /// The goals now, then after every change, in the order they were added.
  /// Removed goals are left out.
  Stream<List<Goal>> watch();

  Future<void> add(String text, GoalRepeat repeat, AppDate on);

  Future<void> setTicked(int id, AppDate on, {required bool ticked});

  /// Hides the goal for good. What was ticked stays stored.
  Future<void> remove(int id, AppDate on);
}
