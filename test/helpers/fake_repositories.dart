import 'dart:async';

import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plan_days.dart';
import 'plan_json.dart';

/// A plan whose loading the test controls. By default it loads at once.
class FakePlanRepository extends Fake implements PlanRepository {
  static final Plan bundled = Plan(
    formatVersion: 1,
    revision: 1,
    phases: [
      for (final phase in objects(planJson(), 'phases'))
        Phase(
          title: phase['title'] as String,
          from: phase['from'] as int,
          to: phase['to'] as int,
        ),
    ],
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

  void fail() => _changes.addError(StateError('unreadable'));

  @override
  Stream<Plan> watch() => Stream.multi((listener) {
    if (_current case final plan?) listener.add(plan);
    final changes = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listeners++;
    listener.onCancel = () {
      listeners--;
      // Not returned: whoever takes only the first plan would wait for it
      // outside a test's own clock.
      unawaited(changes.cancel());
    };
  });

  @override
  Future<void> load() {
    loads++;
    return onLoad(this);
  }

  int refreshes = 0;

  /// What [refresh] does after it is counted.
  FutureOr<void> Function() onRefresh = () {};

  @override
  Future<void> refresh() async {
    refreshes++;
    await onRefresh();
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

  /// Every call that changes a day, in order.
  final List<Object> saves = [];

  /// What those calls do after they are recorded.
  Future<void> Function() onSave = () async {};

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

  @override
  Future<void> setLit(int day, String targetId, {required bool lit}) =>
      _save((day: day, target: targetId, lit: lit));

  @override
  Future<void> setRead(int day, Set<String> itemIds, {required bool read}) =>
      _save((day: day, items: itemIds.join(' '), read: read));

  @override
  Future<void> saveNote(int day, String text) => _save((day: day, note: text));

  @override
  Future<void> beginEarly(int day) => _save((begun: day));

  @override
  Future<void> close({
    required PlanDay day,
    required int hours,
    required String line,
    required AppDate on,
  }) => _save((closed: day, hours: hours, line: line, on: on));

  @override
  Future<void> reopen(int day) => _save((reopened: day));

  Future<void> _save(Object call) {
    saves.add(call);
    return onSave();
  }
}

/// A journey that began on [firstDay] on 1 January, with nothing recorded but
/// what is given.
JourneyProgress begun({
  int firstDay = 4,
  Map<int, DayLog> logs = const {},
  Set<int> begunEarly = const {},
  Map<int, Set<String>> lit = const {},
  Map<int, Set<String>> read = const {},
  Map<int, String> notes = const {},
}) => JourneyProgress(
  startedOn: const AppDate(2027, 1, 1),
  firstDay: firstDay,
  logs: logs,
  begunEarly: begunEarly,
  litTargets: lit,
  readItems: read,
  notes: notes,
);

/// The record of day [day], closed on [on] in January with the targets in
/// [unlit] left. Without a [copy], the saved one could not be read.
DayLog closedLog(
  int day, {
  required int on,
  PlanDay? copy,
  Set<String> unlit = const {},
  int hours = 8,
  String line = '',
}) => DayLog(
  day: day,
  hours: hours,
  line: line,
  closedOn: AppDate(2027, 1, on),
  snapshot: copy,
  unlit: unlit,
);

/// The record of day [day] after it was closed and then opened again.
DayLog reopenedLog(int day, {int hours = 8, String line = ''}) => DayLog(
  day: day,
  hours: hours,
  line: line,
  closedOn: null,
  snapshot: null,
  unlit: const {},
);

/// The bundled plan with [day] in place of its own.
Plan planWith(PlanDay day) => Plan(
  formatVersion: 1,
  revision: 2,
  phases: FakePlanRepository.bundled.phases,
  days: [
    for (final old in FakePlanRepository.bundled.days)
      if (old.number == day.number) day else old,
  ],
);
