import 'dart:async';

import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plan_days.dart';

/// A plan whose loading the test controls. By default it loads at once.
class FakePlanRepository extends Fake implements PlanRepository {
  static final Plan bundled = Plan(
    formatVersion: 1,
    revision: 1,
    phases: const [],
    days: [for (var day = 1; day <= 23; day++) planDay(day)],
  );

  final _changes = StreamController<Plan>.broadcast(sync: true);
  Plan? _current;

  /// What [load] does.
  Future<void> Function(FakePlanRepository plan) onLoad = (plan) async =>
      plan.deliver();

  int loads = 0;

  int listeners = 0;

  void deliver([Plan? plan]) => _changes.add(_current = plan ?? bundled);

  @override
  Stream<Plan> watch() => Stream.multi((listener) {
    if (_current case final plan?) listener.add(plan);
    final changes = _changes.stream.listen(listener.add);
    listeners++;
    listener.onCancel = () {
      listeners--;
      return changes.cancel();
    };
  });

  @override
  Future<void> load() {
    loads++;
    return onLoad(this);
  }
}

/// A journey whose stream the test controls. It says nothing until told to,
/// and tells a new listener what it said last.
class FakeJourneyRepository extends Fake implements JourneyRepository {
  final _listeners = <MultiStreamController<JourneyProgress?>>{};
  void Function(MultiStreamController<JourneyProgress?>)? _last;

  /// How many times [watch] has been listened to.
  int reads = 0;

  int get listeners => _listeners.length;

  final List<({int firstDay, AppDate on})> starts = [];

  /// What [start] does after it is recorded.
  Future<void> Function() onStart = () async {};

  void deliver(JourneyProgress? progress) => _tell((to) => to.add(progress));

  /// Answers whoever listens next, telling nobody who listens now.
  void deliverToNext(JourneyProgress? progress) =>
      _last = (to) => to.add(progress);

  void fail() => _tell((to) => to.addError(StateError('unreadable')));

  void _tell(void Function(MultiStreamController<JourneyProgress?>) say) {
    _last = say;
    _listeners.toList().forEach(say);
  }

  @override
  Stream<JourneyProgress?> watch() => Stream.multi((listener) {
    reads++;
    _listeners.add(listener);
    listener.onCancel = () => _listeners.remove(listener);
    _last?.call(listener);
  });

  @override
  Future<void> start({required int firstDay, required AppDate on}) {
    starts.add((firstDay: firstDay, on: on));
    return onStart();
  }
}

/// A journey that began on [firstDay] and has nothing recorded.
JourneyProgress begun({int firstDay = 4}) => JourneyProgress(
  startedOn: const AppDate(2027, 1, 1),
  firstDay: firstDay,
  logs: const {},
  begunEarly: const {},
  litTargets: const {},
  readItems: const {},
  notes: const {},
);
