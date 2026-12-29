import 'dart:async';

import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/day_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';

void main() {
  final day8 = planDay(8);
  final [item1, item2, item3] = [for (final item in day8.reading) item.id];

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
  });

  DayCubit create([int number = 8]) {
    final cubit = DayCubit(plan, journey, ReopenDay(journey), number);
    addTearDown(cubit.close);
    return cubit;
  }

  Future<DayCubit> showing([int number = 8]) async {
    final cubit = create(number);
    await pumpEventQueue();
    return cubit;
  }

  DayReady ready(DayCubit cubit) => cubit.state as DayReady;

  Future<void> broken() async => throw Exception('disk full');

  group('what is shown', () {
    for (final first in ['plan', 'journey']) {
      test('waits for both, the $first first', () async {
        plan = FakePlanRepository();
        journey = FakeJourneyRepository();
        final cubit = await showing();
        expect(cubit.state, const DayLoading());
        void tell({required bool ofPlan}) =>
            ofPlan ? plan.deliver() : journey.deliver(begun(firstDay: 8));
        tell(ofPlan: first == 'plan');
        await pumpEventQueue();
        expect(cubit.state, const DayLoading());
        tell(ofPlan: first != 'plan');
        await pumpEventQueue();
        expect(ready(cubit).day, day8);
      });
    }

    test(
      'an open day has its own ticks and note, and follows the plan',
      () async {
        journey.deliver(
          begun(
            firstDay: 8,
            read: {
              8: {item1, 'gone'},
              9: {item2},
            },
            notes: {8: 'mine', 9: 'other'},
          ),
        );
        final cubit = await showing();
        expect(
          cubit.state,
          DayReady(day: day8, read: {item1}, note: 'mine', isClosed: false),
        );
        final changed = planDay(8, title: 'Changed');
        plan.deliver(planWith(changed));
        await pumpEventQueue();
        expect(ready(cubit).day, changed);
      },
    );

    test('a day after the open one can be ticked', () async {
      final cubit = await showing(12);
      expect(ready(cubit).isClosed, isFalse);
      final item = planDay(12).reading.first.id;
      expect(cubit.toggleRead(item), isTrue);
      expect(journey.saves, [(day: 12, items: item, read: true)]);
    });

    test('a closed day is its saved copy with its real ticks', () async {
      final copy = planDay(8, title: 'As it was');
      journey.deliver(
        begun(
          firstDay: 8,
          logs: {8: closedLog(8, on: 1, copy: copy)},
          read: {
            8: {item2},
          },
        ),
      );
      final cubit = await showing();
      expect(
        cubit.state,
        DayReady(
          day: copy,
          read: {item2},
          note: '',
          isClosed: true,
          canReopen: true,
        ),
      );
      expect(cubit.toggleRead(item1), isFalse);
      expect(journey.saves, isEmpty);
    });

    test('a closed day whose copy is damaged comes from the plan', () async {
      journey.deliver(begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}));
      final cubit = await showing();
      expect((ready(cubit).day, ready(cubit).isClosed), (day8, true));
    });

    test('a day finished before the app is closed and all read', () async {
      final cubit = await showing(7);
      final items = planDay(7).reading;
      expect(ready(cubit).isClosed, isTrue);
      expect(ready(cubit).read, {for (final item in items) item.id});
      expect(cubit.toggleRead(items.first.id), isFalse);
    });

    test('closing and reopening are followed', () async {
      final cubit = await showing();
      journey.deliver(begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}));
      await pumpEventQueue();
      expect(ready(cubit).isClosed, isTrue);
      journey.deliver(begun(firstDay: 8, logs: {8: reopenedLog(8)}));
      await pumpEventQueue();
      expect(ready(cubit).isClosed, isFalse);
    });

    test('progress that vanishes changes nothing', () async {
      final cubit = await showing();
      final before = cubit.state;
      journey.deliver(null);
      await pumpEventQueue();
      expect(cubit.state, before);
    });
  });

  group('ticks', () {
    test('flip the last wish, and show only what is saved', () async {
      final cubit = await showing();
      final before = cubit.state;
      expect(
        [for (var i = 0; i < 3; i++) cubit.toggleRead(item1)],
        [true, false, true],
      );
      expect(journey.saves, [
        for (final read in [true, false, true])
          (day: 8, items: item1, read: read),
      ]);
      await pumpEventQueue();
      expect(cubit.state, before);
    });

    test('a wish is forgotten once the progress shows it', () async {
      final cubit = await showing();
      cubit.toggleRead(item1);
      await pumpEventQueue();
      journey.deliver(
        begun(
          firstDay: 8,
          read: {
            8: {item3},
          },
        ),
      );
      await pumpEventQueue();
      expect(cubit.toggleRead(item1), isTrue);
    });

    test('a wish is forgotten when the plan changes', () async {
      final cubit = await showing();
      cubit.toggleRead(item1);
      await pumpEventQueue();
      plan.deliver(planWith(planDay(8, title: 'Changed')));
      await pumpEventQueue();
      expect(cubit.toggleRead(item1), isTrue);
    });

    test('an item that is not in the day does nothing', () async {
      final cubit = await showing();
      expect(cubit.toggleRead('gone'), isFalse);
      expect(journey.saves, isEmpty);
    });

    test('a failure is told until a later tick is saved', () async {
      final cubit = await showing();
      journey.onSave = broken;
      cubit.toggleRead(item1);
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isTrue);
      expect(ready(cubit).read, isEmpty);

      journey.onSave = () async {};
      cubit.noteChanged('a note says nothing about the tick');
      await cubit.flush();
      expect(ready(cubit).hasFailed, isTrue);
      expect(cubit.toggleRead(item1), isTrue);
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isFalse);
    });
  });

  group('notes', () {
    /// Runs [body] in fake time with a cubit that shows Day 8.
    void inTime(void Function(FakeAsync time, DayCubit cubit) body) =>
        fakeAsync((time) {
          final cubit = DayCubit(plan, journey, ReopenDay(journey), 8);
          time.flushMicrotasks();
          body(time, cubit);
          unawaited(cubit.close());
          time.flushTimers();
        });

    ({int day, String note}) saved(String text) => (day: 8, note: text);

    test('are saved half a second after typing stops', () {
      inTime((time, cubit) {
        cubit.noteChanged('a');
        time.elapse(const Duration(milliseconds: 400));
        cubit.noteChanged('ab');
        time.elapse(const Duration(milliseconds: 499));
        expect(journey.saves, isEmpty);
        time.elapse(const Duration(milliseconds: 1));
        expect(journey.saves, [saved('ab')]);
        time.elapse(const Duration(seconds: 5));
        expect(journey.saves, hasLength(1));
      });
    });

    test('are saved at once on flush, and only once', () {
      inTime((time, cubit) {
        cubit.noteChanged('a');
        unawaited(cubit.flush());
        expect(journey.saves, [saved('a')]);
        unawaited(cubit.flush());
        time.elapse(const Duration(seconds: 1));
        expect(journey.saves, hasLength(1));
      });
    });

    test('that are as saved are not written', () {
      journey.deliver(begun(firstDay: 8, notes: {8: 'old'}));
      inTime((time, cubit) {
        cubit
          ..noteChanged('older')
          ..noteChanged('old');
        time.elapse(const Duration(seconds: 1));
        unawaited(cubit.flush());
        time.flushMicrotasks();
        expect(journey.saves, isEmpty);
      });
    });

    test('can be cleared', () {
      journey.deliver(begun(firstDay: 8, notes: {8: 'old'}));
      inTime((time, cubit) {
        cubit.noteChanged('');
        time.elapse(const Duration(seconds: 1));
        expect(journey.saves, [saved('')]);
      });
    });

    /// Makes every save wait to be ended by the test.
    List<Completer<void>> holdSaves() {
      final saving = <Completer<void>>[];
      journey.onSave = () {
        saving.add(Completer());
        return saving.last.future;
      };
      return saving;
    }

    void failNow(Completer<void> save) =>
        save.completeError(Exception('disk full'));

    test('are sent in order, without waiting for the one before', () {
      inTime((time, cubit) {
        final saving = holdSaves();
        for (final text in ['a', 'ab', 'abc']) {
          cubit.noteChanged(text);
          time.elapse(const Duration(milliseconds: 500));
        }
        expect(journey.saves, [saved('a'), saved('ab'), saved('abc')]);
        // The last one is on its way, so it is not sent twice.
        unawaited(cubit.flush());
        expect(journey.saves, hasLength(3));
        for (final save in saving) {
          save.complete();
        }
      });
    });

    test('typed back during a save are sent again', () {
      inTime((time, cubit) {
        final saving = holdSaves();
        for (final text in ['a', '']) {
          cubit.noteChanged(text);
          unawaited(cubit.flush());
        }
        expect(journey.saves, [saved('a'), saved('')]);
        for (final save in saving) {
          save.complete();
        }
      });
    });

    for (final order in [
      [0, 1],
      [1, 0],
    ]) {
      test('flush ends when everything sent has finished, in the order '
          '$order', () {
        inTime((time, cubit) {
          final saving = holdSaves();
          var done = 0;
          cubit.noteChanged('a');
          unawaited(cubit.flush());
          cubit.noteChanged('ab');
          unawaited(cubit.flush().then((_) => done++));
          // Nothing new to send, but there is something to wait for.
          unawaited(cubit.flush().then((_) => done++));
          saving[order.first].complete();
          time.flushMicrotasks();
          expect(done, 0);
          saving[order.last].complete();
          time.flushMicrotasks();
          expect(done, 2);
        });
      });
    }

    for (final isNewestSaved in [true, false]) {
      test('an older result says nothing once the newest has '
          '${isNewestSaved ? 'been saved' : 'failed'}', () {
        inTime((time, cubit) {
          final saving = holdSaves();
          for (final text in ['a', 'ab']) {
            cubit.noteChanged(text);
            unawaited(cubit.flush());
          }
          isNewestSaved ? saving[1].complete() : failNow(saving[1]);
          time.flushMicrotasks();
          expect(ready(cubit).hasFailed, !isNewestSaved);
          isNewestSaved ? failNow(saving[0]) : saving[0].complete();
          time.flushMicrotasks();
          expect(ready(cubit).hasFailed, !isNewestSaved);

          // Only a text whose own save failed is sent again.
          unawaited(cubit.flush());
          expect(journey.saves, hasLength(isNewestSaved ? 2 : 3));
          if (!isNewestSaved) saving[2].complete();
        });
      });
    }

    test('that could not be saved are told and tried again', () {
      inTime((time, cubit) {
        journey.onSave = broken;
        cubit.noteChanged('a');
        time.elapse(const Duration(milliseconds: 500));
        expect(ready(cubit).hasFailed, isTrue);
        time.elapse(const Duration(minutes: 1));
        expect(journey.saves, hasLength(1));

        unawaited(cubit.flush());
        time.flushMicrotasks();
        expect(journey.saves, [saved('a'), saved('a')]);
        expect(ready(cubit).hasFailed, isTrue);

        journey.onSave = () async {};
        cubit.noteChanged('ab');
        expect(ready(cubit).hasFailed, isTrue);
        time.elapse(const Duration(milliseconds: 500));
        expect(journey.saves.last, saved('ab'));
        expect(ready(cubit).hasFailed, isFalse);
      });
    });

    test('put back as they were after a failure clear the message', () {
      inTime((time, cubit) {
        journey.onSave = broken;
        cubit.noteChanged('a');
        time.elapse(const Duration(milliseconds: 500));
        journey.onSave = () async {};
        cubit.noteChanged('');
        time.elapse(const Duration(milliseconds: 500));
        expect(ready(cubit).hasFailed, isFalse);
      });
    });

    test('that failed as the page was left are tried again as it closes', () {
      inTime((time, cubit) {
        journey.onSave = broken;
        cubit.noteChanged('a');
        unawaited(cubit.flush());
        time.flushMicrotasks();
        journey.onSave = () async {};
        unawaited(cubit.close());
        expect(journey.saves, [saved('a'), saved('a')]);
      });
    });

    test('stay editable once the day is closed', () async {
      journey.deliver(begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}));
      final cubit = await showing();
      cubit.noteChanged('later');
      await cubit.flush();
      expect(journey.saves, [saved('later')]);
    });

    test('cannot be typed before the saved ones have loaded', () async {
      journey = FakeJourneyRepository();
      final cubit = await showing();
      cubit.noteChanged('too soon');
      await cubit.flush();
      journey.deliver(begun(firstDay: 8, notes: {8: 'old'}));
      await pumpEventQueue();
      await cubit.flush();
      expect(journey.saves, isEmpty);
      expect(ready(cubit).note, 'old');
    });

    for (final isBroken in [false, true]) {
      test('are saved as the page closes, even if that '
          '${isBroken ? 'fails' : 'is slow'}', () async {
        final observer = _Observer();
        Bloc.observer = observer;
        addTearDown(() => Bloc.observer = const _Silent());
        final cubit = await showing();
        final saving = holdSaves();
        cubit.noteChanged('a');
        unawaited(cubit.flush());
        cubit.noteChanged('ab');
        final states = <DayState>[];
        cubit.stream.listen(states.add);
        await cubit.close();
        expect(journey.saves, [saved('a'), saved('ab')]);

        saving[0].complete();
        isBroken ? failNow(saving[1]) : saving[1].complete();
        await pumpEventQueue();
        expect(states, isEmpty);
        expect(observer.errors, hasLength(isBroken ? 1 : 0));
      });
    }
  });

  group('progress that cannot be read', () {
    test('is told, and can be tried again', () async {
      journey.fail();
      final cubit = await showing();
      expect(cubit.state, const DayFailed());

      cubit.retry();
      await pumpEventQueue();
      expect(cubit.state, const DayFailed());
      expect((journey.listeners, plan.listeners), (1, 1));

      journey.deliverToNext(begun(firstDay: 8));
      cubit.retry();
      await pumpEventQueue();
      expect(ready(cubit).day, day8);
    });

    test('keeps the last good state once there is one', () async {
      final cubit = await showing();
      final before = cubit.state;
      journey.fail();
      plan.fail();
      await pumpEventQueue();
      expect(cubit.state, before);
      cubit.retry();
      expect(journey.reads, 1);
    });
  });

  test('closing lets go of everything', () async {
    final cubit = await showing();
    await cubit.close();
    await pumpEventQueue();
    expect((plan.listeners, journey.listeners), (0, 0));
  });

  group('a failed reopening', () {
    final closed = begun(firstDay: 8, logs: {8: closedLog(8, on: 1)});

    Future<DayCubit> failed() async {
      journey
        ..deliver(closed)
        ..onSave = broken;
      final cubit = await showing();
      expect(await cubit.reopen(), isFalse);
      expect(ready(cubit).hasFailed, isTrue);
      return cubit;
    }

    test('is no longer told once a later note is saved', () async {
      final cubit = await failed();
      cubit.noteChanged('one');
      await cubit.flush();
      expect(ready(cubit).hasFailed, isTrue);
      journey.onSave = () async {};
      cubit.noteChanged('two');
      await cubit.flush();
      expect(ready(cubit).hasFailed, isFalse);
    });

    test('is no longer told once a later tick is saved', () async {
      final cubit = await failed();
      // Reopened after all, so it can be ticked.
      journey
        ..deliver(begun(firstDay: 8, logs: {8: reopenedLog(8)}))
        ..onSave = () async {};
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isTrue);
      cubit.toggleRead(item1);
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isFalse);
    });

    test('is no longer told while it is tried again', () async {
      final cubit = await failed();
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      final again = cubit.reopen();
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isFalse);
      saving.complete();
      expect(await again, isTrue);
    });

    test('is still told when a note sent before it is saved', () async {
      journey.deliver(closed);
      final cubit = await showing();
      final reopening = Completer<void>();
      final saving = Completer<void>();
      journey.onSave = () => reopening.future;
      final result = cubit.reopen();
      await pumpEventQueue();
      journey.onSave = () => saving.future;
      cubit.noteChanged('typed meanwhile');
      unawaited(cubit.flush());
      reopening.completeError(Exception('disk full'));
      expect(await result, isFalse);
      saving.complete();
      await pumpEventQueue();
      expect(ready(cubit).hasFailed, isTrue);
    });
  });
}

class _Observer extends BlocObserver {
  final List<Object> errors = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    errors.add(error);
  }
}

class _Silent extends BlocObserver {
  const new();
}
