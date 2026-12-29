import 'dart:async';

import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Goals whose stream the test controls. It says nothing until told to, and
/// tells a new listener what it said last.
class FakeGoalsRepository extends Fake implements GoalsRepository {
  final _listeners = <MultiStreamController<List<Goal>>>{};
  void Function(MultiStreamController<List<Goal>>)? _last;

  int get listeners => _listeners.length;

  /// Every call that changes a goal, in order.
  final List<Object> saves = [];

  /// What those calls do after they are recorded.
  Future<void> Function() onSave = () async {};

  void deliver(List<Goal> goals) => _tell((to) => to.add(goals));

  /// Answers whoever listens next, telling nobody who listens now.
  void deliverToNext(List<Goal> goals) => _last = (to) => to.add(goals);

  void fail() => _tell((to) => to.addError(StateError('unreadable')));

  void _tell(void Function(MultiStreamController<List<Goal>>) say) {
    _last = say;
    _listeners.toList().forEach(say);
  }

  @override
  Stream<List<Goal>> watch() => Stream.multi((listener) {
    _listeners.add(listener);
    listener.onCancel = () => _listeners.remove(listener);
    _last?.call(listener);
  });

  @override
  Future<void> add(String text, GoalRepeat repeat, AppDate on) =>
      _save((added: text, repeat: repeat, on: on));

  @override
  Future<void> setTicked(int id, AppDate on, {required bool ticked}) =>
      _save((goal: id, on: on, ticked: ticked));

  @override
  Future<void> remove(int id, AppDate on) => _save((removed: id, on: on));

  Future<void> _save(Object call) {
    saves.add(call);
    return onSave();
  }
}

/// A goal made on 1 January 2027, ticked on the days of January in [tickedOn].
Goal goal(
  int id,
  String text, {
  GoalRepeat repeat = GoalRepeat.daily,
  Set<int> tickedOn = const {},
}) => Goal(
  id: id,
  text: text,
  repeat: repeat,
  createdOn: const AppDate(2027, 1, 1),
  tickedOn: {for (final day in tickedOn) AppDate(2027, 1, day)},
);
