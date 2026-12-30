import 'dart:async';

import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_state.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/plan_days.dart';

const _build = 'Build SyncKit';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final day8 = planDay(8);
  final items = {for (final item in day8.reading) item.id};
  // The first day of the journey, so day 8 is open.
  final ten = DateTime(2027, 1, 1, 10);

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    sittings = FakeSittingRepository()..deliver([]);
  });

  /// Runs [body] with a cubit for a lamp of day 8, [after] minutes past ten.
  void run(
    void Function(FakeAsync async, LotusCubit cubit) body, {
    int after = 0,
    int day = 8,
    String targetId = 'd08-build',
  }) => fakeAsync((async) {
    final cubit = LotusCubit(
      plan,
      journey,
      sittings,
      day: day,
      targetId: targetId,
    );
    async.flushMicrotasks();
    body(async, cubit);
    unawaited(cubit.close());
    async.flushMicrotasks();
    expect(async.pendingTimers, isEmpty);
  }, initialTime: ten.add(Duration(minutes: after)));

  void deliver(FakeAsync async, List<Sitting> all) {
    sittings.deliver(all);
    async.flushMicrotasks();
  }

  /// What [call] answers, once everything that can happen now has.
  bool? answer(FakeAsync async, Future<bool> Function() call) {
    bool? answer;
    unawaited(call().then((value) => answer = value));
    async.flushMicrotasks();
    return answer;
  }

  group('what is shown', () {
    test('waits for all three', () {
      plan = FakePlanRepository();
      journey = FakeJourneyRepository();
      sittings = FakeSittingRepository();
      run((async, cubit) {
        plan.deliver();
        journey.deliver(begun(firstDay: 8));
        async.flushMicrotasks();
        expect(cubit.state, const LotusLoading());
        deliver(async, []);
        expect(cubit.state, isA<LotusClosed>());
      });
    });

    test('a lamp with no sitting is a closed bud', () {
      sittings.deliver([sittingAt(ten, day: 7)]);
      run(after: 600, (async, cubit) {
        expect(cubit.state, const LotusClosed(lamp: _build, minutes: 45));
      });
    });

    test('offers the length used last, with any lamp', () {
      for (final (minutes, offered) in [(25, 25), (90, 90), (50, 45)]) {
        sittings.deliver([
          sittingAt(ten, day: 7, minutes: 60, stopped: 5),
          sittingAt(ten, day: 7, minutes: minutes, stopped: 5),
        ]);
        run(after: 600, (async, cubit) {
          expect((cubit.state as LotusClosed).minutes, offered);
        });
      }
    });

    test('opens, and tells only when the words change', () {
      final sitting = sittingAt(ten);
      sittings.deliver([sitting]);
      run((async, cubit) {
        final told = <LotusState>[cubit.state];
        final listening = cubit.stream.listen(told.add);
        async.elapse(const Duration(minutes: 46));
        expect(told, [
          for (var left = 45; left > 0; left--)
            LotusOpening(lamp: _build, sitting: sitting, minutesLeft: left),
          LotusOpen(lamp: _build, sitting: sitting, isLit: false),
        ]);
        unawaited(listening.cancel());
      });
    });

    test('rests when paused, also hours later', () {
      final sitting = sittingAt(ten, stopped: 19);
      sittings.deliver([sitting]);
      run(after: 300, (async, cubit) {
        expect(
          cubit.state,
          LotusResting(lamp: _build, sitting: sitting, minutesLeft: 26),
        );
      });
    });

    test('whether it is open is asked of the last sitting alone', () {
      final last = sittingAt(ten, before: 30, stopped: 5);
      sittings.deliver([
        sittingAt(ten, stopped: 30),
        sittingAt(ten, stopped: 30),
        last,
      ]);
      run(after: 300, (async, cubit) {
        expect(
          cubit.state,
          LotusResting(lamp: _build, sitting: last, minutesLeft: 10),
        );
      });
    });

    test('back after hours, it is open at once', () {
      sittings.deliver([sittingAt(ten)]);
      run(after: 5, (async, cubit) {
        [
          AppLifecycleState.resumed,
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
        ].forEach(binding.handleAppLifecycleStateChanged);
        async.elapse(const Duration(hours: 3));
        expect((cubit.state as LotusOpening).minutesLeft, 40);
        [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ].forEach(binding.handleAppLifecycleStateChanged);
        async.flushMicrotasks();
        expect(cubit.state, isA<LotusOpen>());
      });
    });

    test('paused in the first minute, what was there before is back', () {
      final older = sittingAt(ten, stopped: 10);
      run(after: 60, (async, cubit) {
        final later = ten.add(const Duration(hours: 1));
        deliver(async, [sittingAt(later)]);
        deliver(async, []);
        expect(cubit.state, isA<LotusClosed>());

        deliver(async, [older, sittingAt(later)]);
        deliver(async, [older]);
        expect((cubit.state as LotusResting).sitting, older);
      });
    });

    test('says which other lotus is opening', () {
      final other = sittingAt(ten, targetId: 'd08-practise');
      sittings.deliver([other]);
      run((async, cubit) {
        const practise = (name: 'Practise the syntax');
        expect((cubit.state as LotusClosed).other, practise);
        deliver(async, [sittingAt(ten, stopped: 5), other]);
        expect((cubit.state as LotusResting).other, practise);
        deliver(async, [sittingAt(ten, targetId: 'd08-gone')]);
        expect((cubit.state as LotusClosed).other, (name: null));
        async.elapse(const Duration(minutes: 45));
        expect((cubit.state as LotusClosed).other, isNull);
      });
    });

    test('the lamp keeps its name when a new plan takes it away', () {
      sittings.deliver([sittingAt(ten)]);
      run((async, cubit) {
        plan.deliver(
          planWith(
            planDay(
              8,
              changes: {
                'targets': [
                  {'id': 'd08-new', 'text': 'New', 'followsReading': false},
                ],
              },
            ),
          ),
        );
        async.flushMicrotasks();
        expect((cubit.state as LotusOpening).lamp, _build);
      });
    });

    test('an unknown lamp or a day that is not open is over', () {
      run(targetId: 'nothing', (async, cubit) {
        expect(cubit.state, const LotusOver());
      });
      run(day: 9, targetId: 'd09-build', (async, cubit) {
        expect(cubit.state, const LotusOver());
      });
      run((async, cubit) {
        journey.deliver(begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}));
        async.flushMicrotasks();
        expect(cubit.state, const LotusOver());
      });
    });

    test('cannot be read at first, and is read again', () {
      for (final fail in [
        () => plan.fail(),
        () => journey.fail(),
        () => sittings.fail(),
      ]) {
        plan = FakePlanRepository();
        journey = FakeJourneyRepository();
        sittings = FakeSittingRepository();
        run((async, cubit) {
          fail();
          async.flushMicrotasks();
          expect(cubit.state, const LotusFailed());
          plan.deliver();
          journey.deliver(begun(firstDay: 8));
          sittings.deliver([]);
          cubit.retry();
          async.flushMicrotasks();
          expect(cubit.state, isA<LotusClosed>());
          expect(
            [plan.listeners, journey.listeners, sittings.listeners],
            [1, 1, 1],
          );
        });
      }
    });
  });

  group('what is saved', () {
    test('begins with the chosen length', () {
      run((async, cubit) {
        cubit.choose(60);
        expect((cubit.state as LotusClosed).minutes, 60);
        expect(answer(async, cubit.begin), isTrue);
        expect(sittings.saves, [(day: 8, target: 'd08-build', minutes: 60)]);
      });
    });

    test('sit again shows the bud until it begins', () {
      final done = sittingAt(ten);
      sittings.deliver([done]);
      run(after: 60, (async, cubit) {
        cubit.sitAgain();
        expect(cubit.state, isA<LotusClosed>());
        expect(answer(async, cubit.begin), isTrue);
        expect(
          cubit.state,
          isA<LotusClosed>().having((s) => s.isSaving, 'isSaving', isTrue),
          reason: 'the open one must not flash up',
        );

        final again = sittingAt(ten.add(const Duration(hours: 1)));
        deliver(async, [done, again]);
        expect((cubit.state as LotusOpening).sitting, again);
        async.elapse(const Duration(minutes: 45));
        expect((cubit.state as LotusOpen).sitting, again);
      });
    });

    test('two begins at once save one', () {
      run((async, cubit) {
        final first = cubit.begin();
        expect(answer(async, cubit.begin), isFalse);
        expect(answer(async, () => first), isTrue);
        expect(answer(async, cubit.begin), isFalse, reason: 'no news yet');
        expect(sittings.saves, hasLength(1));
      });
    });

    test('pauses and goes on', () {
      sittings.deliver([sittingAt(ten)]);
      run(after: 5, (async, cubit) {
        expect(answer(async, cubit.pause), isTrue);
        deliver(async, [sittingAt(ten, stopped: 5)]);
        expect(answer(async, cubit.goOn), isTrue);
        expect(sittings.saves, ['pause', (day: 8, wentOn: 'd08-build')]);
      });
    });

    test('lighting follows the reading', () {
      for (final (id, save) in <(String, Object)>[
        ('d08-build', (day: 8, target: 'd08-build', lit: true)),
        ('d08-read', (day: 8, items: items.join(' '), read: true)),
      ]) {
        journey.saves.clear();
        sittings.deliver([sittingAt(ten, targetId: id)]);
        run(after: 60, targetId: id, (async, cubit) {
          expect(answer(async, cubit.light), isTrue);
          expect(journey.saves, [save]);
          journey.deliver(
            begun(
              firstDay: 8,
              lit: {
                8: {id},
              },
              read: {8: items},
            ),
          );
          async.flushMicrotasks();
          expect((cubit.state as LotusOpen).isLit, isTrue);
        });
        journey.deliver(begun(firstDay: 8));
      }
    });

    test('knows the last lamp of the day', () {
      sittings.deliver([sittingAt(ten)]);
      run(after: 60, (async, cubit) {
        expect(cubit.isLastUnlit, isFalse);
        journey.deliver(
          begun(
            firstDay: 8,
            read: {8: items},
            lit: {
              8: {
                for (final PlanTarget(:id) in day8.targets)
                  if (id != 'd08-build') id,
              },
            },
          ),
        );
        async.flushMicrotasks();
        expect(cubit.isLastUnlit, isTrue);
      });
    });

    test('a failure says so and changes nothing', () {
      Future<void> fail() async => throw StateError('full');
      sittings.onSave = fail;
      journey.onSave = fail;
      for (final (all, call)
          in <(List<Sitting>, Future<bool> Function(LotusCubit))>[
            ([], (cubit) => cubit.begin()),
            ([sittingAt(ten, minutes: 90)], (cubit) => cubit.pause()),
            ([sittingAt(ten, stopped: 5)], (cubit) => cubit.goOn()),
            ([sittingAt(ten)], (cubit) => cubit.light()),
          ]) {
        sittings.deliver(all);
        run(after: 60, (async, cubit) {
          final kind = cubit.state.runtimeType;
          for (final times in [1, 2]) {
            expect(answer(async, () => call(cubit)), isFalse);
            expect(cubit.state.runtimeType, kind);
            expect(
              cubit.state,
              isA<LotusShown>()
                  .having((s) => s.hasFailed, 'hasFailed', isTrue)
                  .having((s) => s.isSaving, 'isSaving', isFalse)
                  .having((s) => s.failures, 'failures', times),
            );
          }
        });
      }
    });

    test('a failure is forgotten once there is nothing left to try', () {
      Matcher failed({required bool has}) =>
          isA<LotusShown>().having((s) => s.hasFailed, 'hasFailed', has);

      sittings
        ..onSave = (() async => throw StateError('full'))
        ..deliver([sittingAt(ten)]);
      run(after: 43, (async, cubit) {
        answer(async, cubit.pause);
        async.elapse(const Duration(minutes: 1));
        expect(cubit.state, failed(has: true));
        async.elapse(const Duration(minutes: 1));
        expect(cubit.state, isA<LotusOpen>());
        expect(cubit.state, failed(has: false));
      });

      sittings.deliver([]);
      run((async, cubit) {
        answer(async, cubit.begin);
        expect(cubit.state, failed(has: true));
        cubit.choose(25);
        expect(cubit.state, failed(has: false));
      });
    });

    test('leaving before it is saved is no error', () {
      run((async, cubit) {
        final saved = Completer<void>();
        sittings.onSave = () => saved.future;
        final beginning = cubit.begin();
        unawaited(cubit.close());
        saved.complete();
        expect(answer(async, () => beginning), isTrue);
      });
    });
  });
}
