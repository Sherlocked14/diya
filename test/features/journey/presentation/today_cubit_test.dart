import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/journey/presentation/drift_label.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/database.dart';
import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/plan_json.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final day8 = planDay(8);
  final [read, practise, build, _, push] = day8.targets;
  final [item1, item2, item3] = [for (final item in day8.reading) item.id];
  final all = [item1, item2, item3].join(' ');

  /// Day 8 with one more thing to read.
  final longerDay8 = planDay(
    8,
    changes: {
      'reading': [
        for (final PlanItem(:id, :text) in day8.reading)
          {'id': id, 'text': text},
        {'id': 'd08-new', 'text': 'New'},
      ],
    },
  );

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late DateTime now;
  late _Moment moment;

  setUp(() {
    plan = FakePlanRepository();
    journey = FakeJourneyRepository();
    now = DateTime(2027, 1, 1, 10);
    moment = withClock(Clock(() => now), _Moment.new);
    addTearDown(moment.close);
  });

  void moveTo(DateTime time) {
    now = time;
    withClock(Clock.fixed(time), moment.refresh);
  }

  TodayCubit create([JourneyRepository? repository]) {
    final journeys = repository ?? journey;
    return TodayCubit(plan, journeys, BeginNextDay(plan, journeys), moment);
  }

  /// A cubit that shows Day 8 on its own date, with nothing done.
  Future<TodayCubit> showing() async {
    plan.deliver();
    journey.deliver(begun(firstDay: 8));
    final cubit = create();
    addTearDown(cubit.close);
    await pumpEventQueue();
    return cubit;
  }

  List<bool> lit(TodayCubit cubit) => (cubit.state as TodayOpen).lit;
  bool hasFailed(TodayCubit cubit) => (cubit.state as TodayOpen).hasFailed;

  test('the drift is said in words up to nine', () {
    expect(driftLabel(0), 'On time');
    expect(driftLabel(1), 'One day behind');
    expect(driftLabel(2), 'Two days behind');
    expect(driftLabel(9), 'Nine days behind');
    expect(driftLabel(10), '10 days behind');
    expect(driftLabel(12), '12 days behind');
    expect(driftLabel(-1), 'One day ahead');
    expect(driftLabel(-3), 'Three days ahead');
    expect(driftLabel(-11), '11 days ahead');
  });

  group('what is shown', () {
    for (final first in ['plan', 'journey']) {
      test('waits for both, the $first first', () async {
        final cubit = create();
        addTearDown(cubit.close);
        await pumpEventQueue();
        expect(cubit.state, const TodayLoading());
        void tell({required bool ofPlan}) =>
            ofPlan ? plan.deliver() : journey.deliver(begun(firstDay: 8));
        tell(ofPlan: first == 'plan');
        await pumpEventQueue();
        expect(cubit.state, const TodayLoading());
        tell(ofPlan: first != 'plan');
        await pumpEventQueue();
        expect(cubit.state, isA<TodayOpen>());
      });
    }

    test('says where the open day stands', () async {
      final cubit = await showing();
      final state = cubit.state as TodayOpen;
      expect(state.day, day8);
      expect(state.lit, [false, false, false, false, false]);
      expect(state.status.position, 8);
      expect(state.status.totalDays, 23);
      expect(state.status.drift, 0);
      expect(state.status.finishDate, const AppDate(2027, 1, 16));
      expect(state.hasFailed, isFalse);
    });

    blocTest<TodayCubit, TodayState>(
      'equal states are not repeated',
      build: create,
      act: (_) async {
        plan.deliver();
        journey.deliver(begun(firstDay: 8));
        await pumpEventQueue();
        journey.deliver(begun(firstDay: 8));
        plan.deliver();
        await pumpEventQueue();
        moveTo(DateTime(2027, 1, 1, 13));
      },
      expect: () => [isA<TodayOpen>()],
    );

    blocTest<TodayCubit, TodayState>(
      'Read is lit only when every item is read',
      build: create,
      act: (_) async {
        plan.deliver();
        for (final items in [
          {item1, item2},
          {item1, item2, item3},
        ]) {
          journey.deliver(begun(firstDay: 8, read: {8: items}));
          await pumpEventQueue();
        }
      },
      expect: () => [
        isA<TodayOpen>().having((s) => s.lit.first, 'Read', isFalse),
        isA<TodayOpen>().having((s) => s.lit.first, 'Read', isTrue),
      ],
    );

    blocTest<TodayCubit, TodayState>(
      'a lit target missing from a new plan is ignored',
      build: create,
      act: (_) async {
        plan.deliver();
        journey.deliver(
          begun(
            firstDay: 8,
            lit: {
              8: {'d08-practise', 'd08-push'},
            },
          ),
        );
        await pumpEventQueue();
        final targets = objects(planJson(), 'days')[7]['targets'] as List;
        plan.deliver(
          planWith(
            planDay(
              8,
              changes: {
                'targets': [...targets]..removeAt(1),
              },
            ),
          ),
        );
      },
      expect: () => [
        isA<TodayOpen>().having((s) => s.lit, 'lit', [
          false,
          true,
          false,
          false,
          true,
        ]),
        isA<TodayOpen>().having((s) => s.lit, 'lit', [
          false,
          false,
          false,
          true,
        ]),
      ],
      verify: (_) => expect(journey.saves, isEmpty),
    );

    test('lamps are lit only by the records of their own day', () async {
      plan.deliver();
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-push'},
            9: {'d08-build'},
          },
          read: {
            8: {item1},
            9: {item1, item2, item3},
          },
        ),
      );
      final cubit = create();
      addTearDown(cubit.close);
      await pumpEventQueue();
      expect(lit(cubit), [false, false, false, false, true]);
    });

    test('the open day follows the plan', () async {
      final cubit = await showing();
      final changed = planDay(8, title: 'Changed');
      plan.deliver(planWith(changed));
      await pumpEventQueue();
      expect((cubit.state as TodayOpen).day, changed);
    });

    test('progress that vanishes changes nothing', () async {
      final cubit = await showing();
      final before = cubit.state;
      journey.deliver(null);
      await pumpEventQueue();
      moveTo(DateTime(2027, 1, 1, 13));
      await pumpEventQueue();
      expect(cubit.state, before);
    });
  });

  group('a closed day', () {
    final copy = planDay(8, title: 'As it was');

    Future<TodayCubit> closed(int day, {PlanDay? copy}) async {
      plan.deliver();
      journey.deliver(
        begun(
          firstDay: day,
          logs: {day: closedLog(day, on: 1, copy: copy)},
        ),
      );
      final cubit = create();
      addTearDown(cubit.close);
      await pumpEventQueue();
      return cubit;
    }

    test('rests on its saved copy', () async {
      final state = (await closed(8, copy: copy)).state as TodayResting;
      expect(state.day, copy);
      expect(state.status.position, 8);
      expect(state.nextTitle, planDay(9).title);
    });

    test('comes from the plan when the copy cannot be read', () async {
      expect(((await closed(8)).state as TodayResting).day, day8);
    });

    test('ends the journey when it is the last', () async {
      final last = planDay(23, title: 'As it was');
      final state = (await closed(23, copy: last)).state as TodayComplete;
      expect(state.day, last);
      expect(state.status.isComplete, isTrue);
      expect(((await closed(23)).state as TodayComplete).day, planDay(23));
    });

    test('gives way to the next day at 4 am', () async {
      final cubit = await closed(8, copy: copy);
      moveTo(DateTime(2027, 1, 2, 3, 59));
      await pumpEventQueue();
      expect(cubit.state, isA<TodayResting>());
      moveTo(DateTime(2027, 1, 2, 4));
      await pumpEventQueue();
      expect((cubit.state as TodayOpen).day, planDay(9));
    });

    test('can be followed by the next day at once', () async {
      final cubit = await closed(8, copy: copy);
      await withClock(Clock(() => now), cubit.beginNext);
      expect(journey.saves, [(begun: 9)]);
    });

    test('has nothing after it once the journey is complete', () async {
      await (await closed(23)).beginNext();
      expect(journey.saves, isEmpty);
    });

    test('ignores its lamps', () async {
      final cubit = await closed(8, copy: copy);
      expect(cubit.toggleTarget(build), isFalse);
      expect(journey.saves, isEmpty);
    });
  });

  test('an open day cannot be left for the next', () async {
    final cubit = await showing();
    await cubit.beginNext();
    expect(journey.saves, isEmpty);
  });

  test('an open day falls behind at 4 am', () async {
    final cubit = await showing();
    moveTo(DateTime(2027, 1, 2, 4));
    await pumpEventQueue();
    final status = (cubit.state as TodayOpen).status;
    expect(status.drift, 1);
    expect(status.finishDate, const AppDate(2027, 1, 17));
  });

  group('tapping', () {
    blocTest<TodayCubit, TodayState>(
      'lighting Read ticks the whole reading list',
      build: create,
      act: (cubit) async {
        plan.deliver();
        journey.deliver(
          begun(
            firstDay: 8,
            read: {
              8: {item2},
            },
          ),
        );
        await pumpEventQueue();
        expect(cubit.toggleTarget(read), isTrue);
      },
      verify: (_) => expect(journey.saves, [(day: 8, items: all, read: true)]),
    );

    test('putting Read out unticks the whole list', () async {
      final cubit = await showing();
      journey.deliver(
        begun(
          firstDay: 8,
          read: {
            8: {item1, item2, item3},
          },
        ),
      );
      await pumpEventQueue();
      expect(cubit.toggleTarget(read), isFalse);
      expect(journey.saves, [(day: 8, items: all, read: false)]);
    });

    test('a target that is not in the plan does nothing', () async {
      final cubit = await showing();
      expect(cubit.toggleTarget(planDay(9).targets.last), isFalse);
      expect(journey.saves, isEmpty);
    });

    for (final (name, target, save) in [
      ('a lamp', build, (bool on) => (day: 8, target: 'd08-build', lit: on)),
      ('the reading lamp', read, (bool on) => (day: 8, items: all, read: on)),
    ]) {
      test('$name flips the last wish, and shows only what is saved', () async {
        final cubit = await showing();
        final before = cubit.state;
        journey.onSave = () => Completer<void>().future;
        expect(
          [for (var i = 0; i < 3; i++) cubit.toggleTarget(target)],
          [true, false, true],
        );
        expect(journey.saves, [save(true), save(false), save(true)]);
        await pumpEventQueue();
        expect(cubit.state, before);
      });
    }

    test('a wish outlives news of an earlier one', () async {
      final cubit = await showing();
      final saving = <Completer<void>>[];
      journey.onSave = () {
        saving.add(Completer());
        return saving.last.future;
      };
      final litBuild = begun(
        firstDay: 8,
        lit: {
          8: {'d08-build'},
        },
      );
      cubit
        ..toggleTarget(build)
        ..toggleTarget(build);
      saving.first.complete();
      journey.deliver(litBuild);
      await pumpEventQueue();
      expect(lit(cubit)[2], isTrue);
      expect(cubit.toggleTarget(build), isTrue);
    });

    test('a wish lasts until the saved values arrive', () async {
      final cubit = await showing();
      cubit.toggleTarget(build);
      await pumpEventQueue();
      expect(lit(cubit)[2], isFalse);
      expect(cubit.toggleTarget(build), isFalse);
    });

    test('a wish is forgotten once saved values arrive', () async {
      final cubit = await showing();
      cubit.toggleTarget(build);
      await pumpEventQueue();
      // Lit here, then put out from elsewhere before the news came.
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-push'},
          },
        ),
      );
      await pumpEventQueue();
      expect(cubit.toggleTarget(build), isTrue);
    });

    test('a wish is forgotten when the news comes before the answer', () async {
      final cubit = await showing();
      journey.onSave = () async => journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-build'},
          },
        ),
      );
      cubit.toggleTarget(build);
      await pumpEventQueue();
      journey.deliver(begun(firstDay: 8));
      await pumpEventQueue();
      expect(cubit.toggleTarget(build), isTrue);
    });

    test('a saved wish does not outlive the plan it was made on', () async {
      final cubit = await showing();
      expect(cubit.toggleTarget(read), isTrue);
      await pumpEventQueue();
      // The news of that save is still missing.
      plan.deliver(planWith(longerDay8));
      await pumpEventQueue();
      expect(cubit.toggleTarget(read), isTrue);
    });

    test('two lamps tapped quickly both change', () async {
      final cubit = await showing();
      expect(cubit.toggleTarget(build), isTrue);
      expect(cubit.toggleTarget(push), isTrue);
      expect(journey.saves, [
        (day: 8, target: 'd08-build', lit: true),
        (day: 8, target: 'd08-push', lit: true),
      ]);
    });
  });

  group('a save that fails', () {
    Future<void> broken() async => throw Exception('disk full');

    test('is told, and the next tap starts from what is saved', () async {
      final cubit = await showing();
      journey.onSave = broken;
      cubit.toggleTarget(build);
      await pumpEventQueue();
      expect(lit(cubit)[2], isFalse);
      expect(hasFailed(cubit), isTrue);
      expect(cubit.toggleTarget(build), isTrue);
    });

    test('is forgotten after the next success, not before', () async {
      final cubit = await showing();
      journey.onSave = broken;
      cubit.toggleTarget(build);
      await pumpEventQueue();
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-practise'},
          },
        ),
      );
      await pumpEventQueue();
      expect(hasFailed(cubit), isTrue);

      journey.onSave = () async {};
      cubit.toggleTarget(push);
      await pumpEventQueue();
      expect(hasFailed(cubit), isFalse);
    });

    for (final isFailureFirst in [true, false]) {
      test('is still told when a save already under way works '
          '${isFailureFirst ? 'after' : 'before'} it', () async {
        final cubit = await showing();
        final saving = <Completer<void>>[];
        journey.onSave = () {
          saving.add(Completer());
          return saving.last.future;
        };
        cubit
          ..toggleTarget(build)
          ..toggleTarget(read);
        void failBuild() => saving[0].completeError(Exception('disk full'));
        void saveRead() => saving[1].complete();
        isFailureFirst ? failBuild() : saveRead();
        await pumpEventQueue();
        isFailureFirst ? saveRead() : failBuild();
        await pumpEventQueue();
        expect(hasFailed(cubit), isTrue);

        cubit.toggleTarget(push);
        saving[2].complete();
        await pumpEventQueue();
        expect(hasFailed(cubit), isFalse);
      });
    }

    blocTest<TodayCubit, TodayState>(
      'is reported',
      build: create,
      act: (cubit) async {
        plan.deliver();
        journey
          ..deliver(begun(firstDay: 8))
          ..onSave = broken;
        await pumpEventQueue();
        cubit.toggleTarget(build);
      },
      errors: () => [isA<Exception>()],
    );

    test('leaves a later wish for the same lamp alone', () async {
      final cubit = await showing();
      final first = Completer<void>();
      journey.onSave = () => first.future;
      cubit.toggleTarget(build);
      journey.onSave = () => Completer<void>().future;
      cubit
        ..toggleTarget(build)
        ..toggleTarget(build);
      first.completeError(Exception('disk full'));
      await pumpEventQueue();
      expect(cubit.toggleTarget(build), isFalse);
    });

    test('says nothing about another day', () async {
      final cubit = await showing();
      journey.onSave = broken;
      cubit.toggleTarget(build);
      await pumpEventQueue();
      journey.deliver(
        begun(firstDay: 8, logs: {8: closedLog(8, on: 1)}, begunEarly: {9}),
      );
      await pumpEventQueue();
      expect((cubit.state as TodayOpen).day.number, 9);
      expect(hasFailed(cubit), isFalse);
    });

    test('after leaving Today is harmless', () async {
      final cubit = await showing();
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      cubit.toggleTarget(build);
      await cubit.close();
      saving.completeError(Exception('disk full'));
      await pumpEventQueue();
    });
  });

  group('progress that cannot be read', () {
    test('is told, and can be tried again', () async {
      plan.deliver();
      journey.fail();
      final cubit = create();
      addTearDown(cubit.close);
      await pumpEventQueue();
      expect(cubit.state, const TodayFailed());

      cubit.retry();
      await pumpEventQueue();
      expect(cubit.state, const TodayFailed());
      expect(journey.reads, 2);
      expect((journey.listeners, plan.listeners), (1, 1));

      journey.deliverToNext(begun(firstDay: 8));
      cubit.retry();
      await pumpEventQueue();
      expect((cubit.state as TodayOpen).day, day8);
    });

    test('recovers by itself when an answer comes', () async {
      plan.deliver();
      journey.fail();
      final cubit = create();
      addTearDown(cubit.close);
      await pumpEventQueue();
      journey.deliver(begun(firstDay: 8));
      await pumpEventQueue();
      expect(cubit.state, isA<TodayOpen>());
    });

    test('keeps the last good state once there is one', () async {
      final cubit = await showing();
      final before = cubit.state;
      journey.fail();
      await pumpEventQueue();
      expect(cubit.state, before);
      cubit.retry();
      expect(journey.reads, 1);
    });
  });

  test('a plan that cannot be read is told only before there is one', () async {
    journey.deliver(begun(firstDay: 8));
    final cubit = create();
    addTearDown(cubit.close);
    await pumpEventQueue();
    plan.fail();
    await pumpEventQueue();
    expect(cubit.state, const TodayFailed());

    plan.deliver();
    await pumpEventQueue();
    final shown = cubit.state;
    expect(shown, isA<TodayOpen>());
    plan.fail();
    await pumpEventQueue();
    expect(cubit.state, shown);
  });

  test('closing lets go of everything', () async {
    final cubit = await showing();
    expect(moment.listeners, 1);
    await cubit.close();
    await pumpEventQueue();
    expect((plan.listeners, journey.listeners, moment.listeners), (0, 0, 0));
  });

  group('with the real database', () {
    late AppDatabase db;
    late TodayCubit cubit;

    setUp(() async {
      db = memoryDatabase();
      final repository = JourneyRepositoryImpl(
        JourneyLocalDataSource(db),
        const PlanDayCodecImpl(),
      );
      await repository.start(firstDay: 8, on: const AppDate(2027, 1, 1));
      plan.deliver();
      cubit = create(repository);
      addTearDown(cubit.close);
      await cubit.stream.first;
    });

    Future<void> settle() => pumpEventQueue(times: 200);

    for (final (name, target, place) in [
      ('a lamp', build, 2),
      ('the reading lamp', read, 0),
    ]) {
      test('$name tapped twice stays, and three times changes', () async {
        cubit
          ..toggleTarget(target)
          ..toggleTarget(target);
        await settle();
        expect(lit(cubit)[place], isFalse);

        for (var i = 0; i < 3; i++) {
          cubit.toggleTarget(target);
        }
        await settle();
        expect(lit(cubit)[place], isTrue);

        cubit
          ..toggleTarget(target)
          ..toggleTarget(target);
        await settle();
        expect(lit(cubit)[place], isTrue);
      });
    }

    for (final (name, settleFirst) in [
      ('after two quick taps', true),
      ('while two quick taps are saved', false),
    ]) {
      test('a plan that adds reading $name keeps every tick', () async {
        cubit.toggleTarget(read);
        await settle();
        cubit
          ..toggleTarget(read)
          ..toggleTarget(read);
        if (settleFirst) await settle();
        plan.deliver(planWith(longerDay8));
        await settle();
        expect(lit(cubit)[0], isFalse);

        expect(cubit.toggleTarget(read), isTrue);
        await settle();
        expect(lit(cubit)[0], isTrue);
        final rows = await db.select(db.readItems).get();
        expect(
          {for (final row in rows) row.itemId},
          {item1, item2, item3, 'd08-new'},
        );
      });
    }

    test('two lamps tapped quickly both light', () async {
      cubit
        ..toggleTarget(practise)
        ..toggleTarget(read);
      await settle();
      expect(lit(cubit), [true, true, false, false, false]);
    });

    test('a refused save leaves the lamp and says so', () async {
      await failOn(db, 'BEFORE INSERT ON lit_targets');
      cubit.toggleTarget(build);
      await settle();
      expect(lit(cubit)[2], isFalse);
      expect(hasFailed(cubit), isTrue);

      cubit.toggleTarget(read);
      await settle();
      expect(lit(cubit)[0], isTrue);
      expect(hasFailed(cubit), isFalse);
    });
  });
}

/// Counts who listens to the clock.
class _Moment extends MomentCubit {
  int listeners = 0;

  @override
  Stream<Moment> get stream => Stream.multi((listener) {
    listeners++;
    final changes = super.stream.listen(listener.add);
    listener.onCancel = () {
      listeners--;
      return changes.cancel();
    };
  });
}
