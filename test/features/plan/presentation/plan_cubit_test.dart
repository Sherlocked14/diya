import 'package:clock/clock.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/presentation/cubits/plan_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row_kind.dart';
import 'package:diya/features/plan/presentation/cubits/plan_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late DateTime now;
  late MomentCubit moment;

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository();
    now = DateTime(2027, 1, 1, 10);
    moment = withClock(Clock(() => now), MomentCubit.new);
    addTearDown(moment.close);
  });

  void moveTo(DateTime time) {
    now = time;
    withClock(Clock.fixed(time), moment.refresh);
  }

  PlanCubit create() {
    final cubit = PlanCubit(plan, journey, moment);
    addTearDown(cubit.close);
    return cubit;
  }

  Future<PlanCubit> showing(JourneyProgress progress, {DateTime? at}) async {
    if (at != null) moveTo(at);
    journey.deliver(progress);
    final cubit = create();
    await pumpEventQueue();
    return cubit;
  }

  PlanReady ready(PlanCubit cubit) => cubit.state as PlanReady;
  PlanRow row(PlanCubit cubit, int day) => ready(cubit).rows[day - 1];
  AppDate? expected(PlanCubit cubit, int day) => row(cubit, day).expected;

  Map<int, DayLog> closed(int from, int to, {required int lastOn}) => {
    for (var day = from; day <= to; day++)
      day: closedLog(day, on: lastOn, copy: planDay(day)),
  };

  group('expected dates', () {
    test('expected dates move when a day slips', () async {
      final cubit = await showing(
        begun(logs: closed(4, 4, lastOn: 1)),
        at: DateTime(2027, 1, 2, 10),
      );
      expect(row(cubit, 5).kind, PlanRowKind.open);
      expect(expected(cubit, 5), isNull);
      expect(expected(cubit, 6), const AppDate(2027, 1, 3));
      expect(expected(cubit, 9), const AppDate(2027, 1, 6));
      expect(ready(cubit).status.finishDate, const AppDate(2027, 1, 20));

      moveTo(DateTime(2027, 1, 3, 3, 59));
      await pumpEventQueue();
      expect(expected(cubit, 9), const AppDate(2027, 1, 6));
      moveTo(DateTime(2027, 1, 3, 4));
      await pumpEventQueue();
      expect(expected(cubit, 9), const AppDate(2027, 1, 7));
      expect(ready(cubit).status.drift, 1);
      expect(ready(cubit).status.finishDate, const AppDate(2027, 1, 21));
    });

    test('are nearer when a day was begun early', () async {
      final cubit = await showing(
        begun(logs: closed(4, 6, lastOn: 1), begunEarly: {5, 6, 7}),
      );
      expect(row(cubit, 7).kind, PlanRowKind.open);
      expect(expected(cubit, 9), const AppDate(2027, 1, 3));
      expect(ready(cubit).status.drift, -3);
    });

    test('cross a month and a year', () async {
      final cubit = await showing(begun(), at: DateTime(2027, 1, 28, 10));
      expect(expected(cubit, 7), const AppDate(2027, 1, 31));
      expect(expected(cubit, 8), const AppDate(2027, 2, 1));
      moveTo(DateTime(2027, 12, 30, 10));
      await pumpEventQueue();
      expect(expected(cubit, 5), const AppDate(2027, 12, 31));
      expect(expected(cubit, 6), const AppDate(2028, 1, 1));
      moveTo(DateTime(2028, 2, 28, 10));
      await pumpEventQueue();
      expect(expected(cubit, 5), const AppDate(2028, 2, 29));
      expect(expected(cubit, 6), const AppDate(2028, 3, 1));
    });

    test('the last one is when the plan ends', () async {
      for (final progress in [
        begun(),
        begun(logs: closed(4, 8, lastOn: 2)),
        begun(firstDay: 1),
      ]) {
        final cubit = await showing(progress, at: DateTime(2027, 1, 2, 10));
        expect(expected(cubit, 23), ready(cubit).status.finishDate);
      }
    });
  });

  group('resting', () {
    test('while resting no day is marked open', () async {
      final cubit = await showing(begun(logs: closed(4, 8, lastOn: 1)));
      final kinds = [for (final row in ready(cubit).rows) row.kind];
      expect(kinds.take(8), everyElement(PlanRowKind.closed));
      expect(kinds.skip(8), everyElement(PlanRowKind.upcoming));
      expect(expected(cubit, 9), const AppDate(2027, 1, 2));
      expect(expected(cubit, 10), const AppDate(2027, 1, 3));
      expect(ready(cubit).status.position, 8);
    });

    test('ends at 4 am, when the next day opens', () async {
      final cubit = await showing(begun(logs: closed(4, 8, lastOn: 1)));
      moveTo(DateTime(2027, 1, 2, 4));
      await pumpEventQueue();
      expect(row(cubit, 9).kind, PlanRowKind.open);
      expect(expected(cubit, 10), const AppDate(2027, 1, 3));
      expect(ready(cubit).status.position, 9);
    });
  });

  test('a finished plan has every day closed and keeps its date', () async {
    final cubit = await showing(
      begun(firstDay: 22, logs: closed(22, 23, lastOn: 2)),
      at: DateTime(2027, 1, 9, 10),
    );
    expect(
      ready(cubit).rows.map((row) => (row.kind, row.expected)),
      everyElement((PlanRowKind.closed, null)),
    );
    expect(ready(cubit).status.isComplete, isTrue);
    expect(ready(cubit).status.finishDate, const AppDate(2027, 1, 2));
  });

  group('a closed day', () {
    final day8 = planDay(8);
    final [_, _, build, _, push] = day8.targets;

    test('has the texts of its unlit lamps, from the saved copy', () async {
      plan.deliver(
        planWith(
          planDay(
            8,
            title: 'Renamed',
            changes: {
              'targets': [
                {'id': push.id, 'text': 'Reworded', 'followsReading': false},
              ],
            },
          ),
        ),
      );
      final cubit = await showing(
        begun(
          firstDay: 8,
          logs: {
            8: closedLog(8, on: 1, copy: day8, unlit: {push.id, build.id}),
          },
        ),
      );
      // In the order of the day, not of the set.
      expect(row(cubit, 8).unlit, ['Build SyncKit', 'Push to GitHub']);
      expect(row(cubit, 8).title, 'SyncKit');
    });

    test('has none when all were lit, or nothing is known', () async {
      final cubit = await showing(
        begun(
          firstDay: 7,
          logs: {
            7: closedLog(7, on: 1, copy: planDay(7)),
            8: closedLog(8, on: 1, unlit: {push.id}),
          },
          begunEarly: {8},
        ),
      );
      for (final day in [6, 7, 8]) {
        expect(row(cubit, day).kind, PlanRowKind.closed, reason: '$day');
        expect(row(cubit, day).unlit, isEmpty, reason: '$day');
        expect(row(cubit, day).title, planDay(day).title);
      }
    });

    test('is a milestone if its saved copy says so', () async {
      plan.deliver(planWith(planDay(8, changes: {'isMilestone': false})));
      final cubit = await showing(
        begun(firstDay: 8, logs: {8: closedLog(8, on: 1, copy: day8)}),
      );
      expect(row(cubit, 8).isMilestone, isTrue);
    });

    test('has none once it is reopened', () async {
      final cubit = await showing(
        begun(firstDay: 8, logs: {8: reopenedLog(8)}),
      );
      expect(row(cubit, 8).kind, PlanRowKind.open);
      expect(row(cubit, 8).unlit, isEmpty);
    });
  });

  test('titles and milestones come from the plan, and follow it', () async {
    final cubit = await showing(begun());
    expect(
      [
        for (final row in ready(cubit).rows)
          if (row.isMilestone) row.number,
      ],
      [8, 13],
    );
    plan.deliver(planWith(planDay(9, title: 'Renamed')));
    await pumpEventQueue();
    expect(row(cubit, 9).title, 'Renamed');
  });

  test('phases are in the order of their days', () async {
    final Plan(:formatVersion, :revision, :phases, :days) =
        FakePlanRepository.bundled;
    plan.deliver(
      Plan(
        formatVersion: formatVersion,
        revision: revision,
        phases: phases.reversed.toList(),
        days: days,
      ),
    );
    final cubit = await showing(begun());
    expect(ready(cubit).phases, phases);
  });

  test('an answer is waited for, and an equal one changes nothing', () async {
    final cubit = create();
    final states = <PlanState>[];
    final changes = cubit.stream.listen(states.add);
    addTearDown(changes.cancel);
    await pumpEventQueue();
    expect(cubit.state, const PlanLoading());
    for (var i = 0; i < 2; i++) {
      journey.deliver(begun());
      moveTo(DateTime(2027, 1, 1, 13));
      await pumpEventQueue();
    }
    expect(states, hasLength(1));
    journey.deliver(null);
    await pumpEventQueue();
    expect(states, hasLength(1));
  });

  group('progress that cannot be read', () {
    test('is told, and can be tried again', () async {
      journey.fail();
      final cubit = create();
      await pumpEventQueue();
      expect(cubit.state, const PlanFailed());
      journey.deliverToNext(begun());
      cubit.retry();
      await pumpEventQueue();
      expect(cubit.state, isA<PlanReady>());
      expect((journey.listeners, plan.listeners), (1, 1));
    });

    test('keeps the last good state once there is one', () async {
      final cubit = await showing(begun());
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
    final cubit = await showing(begun());
    await cubit.close();
    expect((journey.listeners, plan.listeners), (0, 0));
    moveTo(DateTime(2027, 1, 5, 10));
  });
}
