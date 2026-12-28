import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:flutter/foundation.dart';

class GoalsRepositoryImpl implements GoalsRepository {
  const new(this._local);

  final GoalsLocalDataSource _local;

  @override
  Stream<List<Goal>> watch() =>
      _local.watch().map(_toGoals).distinct(listEquals);

  @override
  Future<void> add(String text, GoalRepeat repeat, AppDate on) =>
      _local.add(text: text, repeat: repeat.name, on: on);

  @override
  Future<void> setTicked(int id, AppDate on, {required bool ticked}) =>
      ticked ? _local.tick(id, on) : _local.untick(id, on);

  @override
  Future<void> remove(int id, AppDate on) => _local.remove(id, on);

  List<Goal> _toGoals(GoalRows rows) {
    final tickedOn = <int, Set<AppDate>>{};
    for (final tick in rows.ticks) {
      (tickedOn[tick.goalId] ??= {}).add(tick.onDate);
    }
    return [
      for (final row in rows.goals)
        Goal(
          id: row.id,
          text: row.body,
          repeat: GoalRepeat.values.byName(row.repeat),
          createdOn: row.createdOn,
          tickedOn: tickedOn[row.id] ?? const {},
        ),
    ];
  }
}
