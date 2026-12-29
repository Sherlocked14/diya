import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/presentation/cubits/goals_cubit.dart';
import 'package:diya/features/goals/presentation/cubits/goals_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_goals_repository.dart';

const _today = AppDate(2027, 1, 1);
const _tomorrow = AppDate(2027, 1, 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final water = goal(1, 'Water');
  final walk = goal(2, 'Walk', tickedOn: {1});
  final reply = goal(3, 'Reply', repeat: GoalRepeat.once);

  late FakeGoalsRepository goals;
  late DateTime now;
  late MomentCubit moment;
  late GoalsCubit cubit;

  /// Runs [body] on a clock that it can move.
  void timed(
    void Function(FakeAsync async) body, {
    List<Goal>? start,
    DateTime? at,
  }) => fakeAsync((async) {
    now = at ?? DateTime(2027, 1, 1, 10);
    goals = FakeGoalsRepository()..deliver(start ?? [water, walk, reply]);
    moment = withClock(Clock(() => now), MomentCubit.new);
    cubit = GoalsCubit(goals, moment);
    async.flushMicrotasks();
    body(async);
    unawaited(cubit.close());
    unawaited(moment.close());
    async.flushMicrotasks();
  });

  void moveTo(FakeAsync async, DateTime time) {
    now = time;
    withClock(Clock.fixed(time), moment.refresh);
    async.flushMicrotasks();
  }

  GoalsReady ready() => cubit.state as GoalsReady;
  List<int> shown() => [for (final goal in ready().goals) goal.id];
  bool tap(int id) => cubit.toggle(id, on: ready().today);
  Future<void> broken() async => throw Exception('disk full');

  group('what is shown', () {
    test('is every goal that belongs to today, in its order', () {
      timed((async) {
        expect(shown(), [1, 2, 3]);
        expect(ready().today, _today);
      });
    });

    test('a daily goal stays, and a one-off leaves the day after its tick', () {
      timed(
        (async) {
          expect(shown(), [1, 2, 3, 4]);
          moveTo(async, DateTime(2027, 1, 2, 3, 59));
          expect(shown(), [1, 2, 3, 4]);
          moveTo(async, DateTime(2027, 1, 2, 4));
          expect(shown(), [1, 2, 3]);
          expect(ready().today, _tomorrow);
        },
        start: [
          water,
          walk,
          reply,
          goal(4, 'Done', repeat: GoalRepeat.once, tickedOn: {1}),
        ],
      );
    });
  });

  group('ticking', () {
    test('each tap flips what was last asked', () {
      timed((async) {
        final answers = [Completer<void>(), Completer<void>()];
        final waiting = [...answers];
        goals.onSave = () => waiting.removeAt(0).future;
        expect([tap(1), tap(1)], [true, false]);
        expect(goals.saves, [
          (goal: 1, on: _today, ticked: true),
          (goal: 1, on: _today, ticked: false),
        ]);
        // Nothing is saved yet, so nothing is shown.
        expect(ready().goals.first, water);
        for (final answer in answers) {
          answer.complete();
        }
        async.flushMicrotasks();
        goals.onSave = () async {};
        expect(tap(1), isTrue);
      });
    });

    test('a ticked goal is unticked', () {
      timed((async) {
        expect(tap(2), isFalse);
        expect(goals.saves, [(goal: 2, on: _today, ticked: false)]);
      });
    });

    test('belongs to the date that was on screen', () {
      timed((async) {
        final before = ready().today;
        moveTo(async, DateTime(2027, 1, 2, 4));
        // The new page is not drawn yet.
        expect(cubit.toggle(1, on: before), isTrue);
        expect(tap(1), isTrue);
        expect(goals.saves, [
          (goal: 1, on: _today, ticked: true),
          (goal: 1, on: _tomorrow, ticked: true),
        ]);
      }, at: DateTime(2027, 1, 2, 3, 59));
    });

    test('a goal that is not shown does nothing', () {
      timed((async) {
        expect(tap(9), isFalse);
        cubit.remove(1);
        expect(tap(1), isFalse);
        expect(goals.saves, isEmpty);
      });
    });

    test('a failure is told until a later save works, or the day ends', () {
      timed((async) {
        goals.onSave = broken;
        tap(1);
        async.flushMicrotasks();
        expect(ready().hasFailed, isTrue);
        goals.onSave = () async {};
        tap(1);
        async.flushMicrotasks();
        expect(goals.saves.last, (goal: 1, on: _today, ticked: true));
        expect(ready().hasFailed, isFalse);

        goals.onSave = broken;
        tap(2);
        async.flushMicrotasks();
        expect(ready().hasFailed, isTrue);
        moveTo(async, DateTime(2027, 1, 1, 13));
        expect(ready().hasFailed, isTrue);
        moveTo(async, DateTime(2027, 1, 2, 4));
        expect(ready().hasFailed, isFalse);
      });
    });

    test('a save already under way says nothing about a later failure', () {
      timed((async) {
        final slow = Completer<void>();
        goals.onSave = () => slow.future;
        tap(1);
        goals.onSave = broken;
        tap(2);
        async.flushMicrotasks();
        slow.complete();
        async.flushMicrotasks();
        expect(ready().hasFailed, isTrue);
      });
    });
  });

  group('adding', () {
    bool? added;
    void add(FakeAsync async, String text) {
      added = null;
      unawaited(cubit.add(text, GoalRepeat.once).then((it) => added = it));
      async.flushMicrotasks();
    }

    test('is trimmed, and dated today', () {
      timed((async) {
        add(async, '  Call home \u00A0');
        expect(added, isTrue);
        expect(goals.saves, [
          (added: 'Call home', repeat: GoalRepeat.once, on: _today),
        ]);
      });
    });

    test('needs more than spaces', () {
      timed((async) {
        for (final text in ['', '   ', '\u00A0']) {
          add(async, text);
          expect(added, isFalse);
        }
        expect(goals.saves, isEmpty);
        expect(ready().hasFailed, isFalse);
      });
    });

    test('happens once at a time', () {
      timed((async) {
        final slow = Completer<void>();
        goals.onSave = () => slow.future;
        add(async, 'Walk');
        add(async, 'Walk');
        expect(added, isFalse);
        expect(goals.saves, hasLength(1));
        slow.complete();
        async.flushMicrotasks();
        add(async, 'Swim');
        expect(goals.saves, hasLength(2));
      });
    });

    test('that fails is told, and can be tried again', () {
      timed((async) {
        goals.onSave = broken;
        add(async, 'Walk');
        expect((added, ready().hasFailed), (false, true));
        goals.onSave = () async {};
        add(async, 'Walk');
        expect((added, ready().hasFailed), (true, false));
      });
    });
  });

  group('removing', () {
    const undoTime = Duration(seconds: 4);
    const justBefore = Duration(milliseconds: 3999);

    test('hides the goal at once, and is written after four seconds', () {
      timed((async) {
        expect(cubit.remove(2), isTrue);
        expect(shown(), [1, 3]);
        expect(ready().removed, 2);
        async.elapse(justBefore);
        expect(goals.saves, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(goals.saves, [(removed: 2, on: _today)]);
        expect(ready().removed, isNull);
        // The news may take a while, and the goal must not flash back.
        expect(shown(), [1, 3]);
        goals.deliver([water, reply]);
        async.flushMicrotasks();
        expect(shown(), [1, 3]);
      });
    });

    test('Undo puts it back in its place with its ticks', () {
      timed((async) {
        cubit.remove(2);
        async.elapse(justBefore);
        cubit.undoRemoval();
        expect(ready().goals, [water, walk, reply]);
        expect(ready().removed, isNull);
        async.elapse(const Duration(minutes: 1));
        expect(goals.saves, isEmpty);
      });
    });

    test('waits ten seconds with a screen reader', () {
      timed((async) {
        cubit.remove(2, hasScreenReader: true);
        async.elapse(const Duration(milliseconds: 9999));
        expect(ready().removed, 2);
        expect(goals.saves, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(goals.saves, hasLength(1));
      });
    });

    test('another goal writes the first at once, and starts anew', () {
      timed((async) {
        cubit.remove(2);
        async.elapse(const Duration(seconds: 3));
        cubit.remove(1);
        expect(goals.saves, [(removed: 2, on: _today)]);
        expect(shown(), [3]);
        expect(ready().removed, 1);
        async.elapse(justBefore);
        expect(goals.saves, hasLength(1));
        cubit.undoRemoval();
        expect(shown(), [1, 3]);
      });
    });

    test('the same goal twice is one removal', () {
      timed((async) {
        expect([cubit.remove(2), cubit.remove(2)], [true, false]);
        async.elapse(undoTime);
        expect(goals.saves, hasLength(1));
      });
    });

    for (final state in [AppLifecycleState.hidden, AppLifecycleState.paused]) {
      test('is written once when the app is ${state.name}', () {
        timed((async) {
          final binding = TestWidgetsFlutterBinding.instance;
          addTearDown(
            () => [
              AppLifecycleState.hidden,
              AppLifecycleState.inactive,
              AppLifecycleState.resumed,
            ].forEach(binding.handleAppLifecycleStateChanged),
          );
          binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          cubit.remove(2);
          expect(goals.saves, isEmpty);
          binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          if (state == AppLifecycleState.paused) {
            binding.handleAppLifecycleStateChanged(state);
          }
          expect(goals.saves, [(removed: 2, on: _today)]);
          expect(ready().removed, isNull);
          async.elapse(const Duration(minutes: 1));
          expect(goals.saves, hasLength(1));
        });
      });
    }

    test('is written when the cubit closes', () {
      timed((async) {
        cubit.remove(2);
        unawaited(cubit.close());
        async.elapse(const Duration(minutes: 1));
        expect(goals.saves, [(removed: 2, on: _today)]);
      });
    });

    test('that fails brings the goal back and says so', () {
      timed((async) {
        goals.onSave = broken;
        cubit.remove(2);
        async.elapse(undoTime);
        expect(ready().goals, [water, walk, reply]);
        expect(ready().hasFailed, isTrue);
        expect(ready().removed, isNull);
        goals.onSave = () async {};
        cubit.remove(2);
        async.elapse(undoTime);
        expect(shown(), [1, 3]);
        expect(ready().hasFailed, isFalse);
      });
    });

    test('a first that fails leaves the second waiting', () {
      timed((async) {
        goals.onSave = broken;
        cubit
          ..remove(2)
          ..remove(1);
        async.flushMicrotasks();
        expect(shown(), [2, 3]);
        expect((ready().removed, ready().hasFailed), (1, true));
      });
    });

    test('goes on while a goal is added, and Undo still works', () {
      timed((async) {
        cubit.remove(2);
        async.elapse(const Duration(seconds: 1));
        unawaited(cubit.add('Swim', GoalRepeat.daily));
        async.flushMicrotasks();
        goals.deliver([water, walk, reply, goal(4, 'Swim')]);
        async.flushMicrotasks();
        expect(goals.saves, [
          (added: 'Swim', repeat: GoalRepeat.daily, on: _today),
        ]);
        expect(shown(), [1, 3, 4]);
        expect(ready().removed, 2);
        cubit.undoRemoval();
        expect(shown(), [1, 2, 3, 4]);
        async.elapse(undoTime);
        expect(goals.saves, hasLength(1));
      });
    });

    test('says nothing about a tick or a goal that was not saved', () {
      timed((async) {
        for (final fail in [
          () => tap(1),
          () => unawaited(cubit.add('Swim', GoalRepeat.daily)),
        ]) {
          goals.onSave = () async {};
          cubit.remove(2);
          goals.onSave = broken;
          fail();
          async.flushMicrotasks();
          goals.onSave = () async {};
          async.elapse(undoTime);
          expect(goals.saves.last, (removed: 2, on: _today));
          expect(ready().hasFailed, isTrue);
          tap(1);
          async.flushMicrotasks();
          expect(ready().hasFailed, isFalse);
          goals
            ..deliver([water, reply])
            ..deliver([water, walk, reply]);
          async.flushMicrotasks();
        }
      });
    });

    test('that fails is not told again once a tick works', () {
      timed((async) {
        goals.onSave = broken;
        cubit.remove(2);
        async.elapse(undoTime);
        expect(ready().hasFailed, isTrue);
        goals.onSave = () async {};
        tap(1);
        async.flushMicrotasks();
        expect(ready().hasFailed, isFalse);
      });
    });

    test('that fails after the page has gone is harmless', () {
      timed((async) {
        goals.onSave = broken;
        cubit.remove(2);
        unawaited(cubit.close());
        async.elapse(undoTime);
      });
    });

    test('a goal restored with an old ID is shown again', () {
      timed((async) {
        cubit.remove(2);
        async.elapse(undoTime);
        goals.deliver([water]);
        async.flushMicrotasks();
        goals.deliver([water, walk]);
        async.flushMicrotasks();
        expect(shown(), [1, 2]);
      });
    });

    test('is dated as the page was, even past 4 am', () {
      timed((async) {
        cubit.remove(2);
        moveTo(async, DateTime(2027, 1, 2, 4));
        async.elapse(undoTime);
        expect(goals.saves, [(removed: 2, on: _today)]);
      });
    });
  });

  group('goals that cannot be read', () {
    test('are told, and can be tried again', () {
      timed((async) {
        final second = GoalsCubit(goals..fail(), moment);
        async.flushMicrotasks();
        expect(second.state, const GoalsFailed());
        goals.deliverToNext([water]);
        second.retry();
        async.flushMicrotasks();
        expect((second.state as GoalsReady).goals, [water]);
        expect(goals.listeners, 2);
        unawaited(second.close());
      });
    });

    test('keep the last good state once there is one', () {
      timed((async) {
        final before = cubit.state;
        goals.fail();
        async.flushMicrotasks();
        expect(cubit.state, before);
      });
    });
  });

  test('closing lets go of the goals', () {
    timed((async) {
      unawaited(cubit.close());
      async.flushMicrotasks();
      expect(goals.listeners, 0);
    });
  });
}
