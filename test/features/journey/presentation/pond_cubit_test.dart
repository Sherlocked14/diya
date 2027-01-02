import 'dart:async';

import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/pond_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/pond_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/plan_days.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final ten = DateTime(2027, 1, 1, 10);
  DateTime after(int minutes) => ten.add(Duration(minutes: minutes));

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;

  setUp(() {
    plan = FakePlanRepository();
    journey = FakeJourneyRepository();
    sittings = FakeSittingRepository();
  });

  /// Runs [body] with a cubit, [at] minutes after ten. Every new state is added
  /// to `told`.
  void run(
    void Function(FakeAsync async, PondCubit cubit, List<PondState> told)
    body, {
    List<Sitting>? all,
    JourneyProgress? progress,
    int at = 600,
  }) => fakeAsync((async) {
    if (all != null) {
      plan.deliver();
      journey.deliver(progress ?? begun(firstDay: 8));
      sittings.deliver(all);
    }
    final cubit = PondCubit(plan, journey, sittings);
    final told = <PondState>[];
    cubit.stream.listen(told.add);
    async.flushMicrotasks();
    body(async, cubit, told);
    unawaited(cubit.close());
    async.flushMicrotasks();
    expect(async.pendingTimers, isEmpty);
    expect([plan.listeners, journey.listeners, sittings.listeners], [0, 0, 0]);
  }, initialTime: after(at));

  PondReady ready(PondCubit cubit) => cubit.state as PondReady;

  List<String> words(PondCubit cubit) => [
    for (final day in ready(cubit).days)
      for (final lotus in day.lotuses) lotus.words,
  ];

  final build = planDay(8).targets
      .singleWhere((target) => target.id == 'd08-build')
      .text;

  test('waits for the plan, the journey and the sittings', () {
    run((async, cubit, _) {
      plan.deliver();
      async.flushMicrotasks();
      journey.deliver(begun(firstDay: 8));
      async.flushMicrotasks();
      expect(cubit.state, const PondLoading());
      sittings.deliver([]);
      async.flushMicrotasks();
      expect(ready(cubit).days, isEmpty);
      expect((ready(cubit).count, ready(cubit).minutes), (0, 0));
    });
  });

  test('the newest day comes first, its lotuses in order, and days without '
      'one are left out', () {
    run(
      all: [
        sittingAt(ten, stopped: 20),
        sittingAt(after(30), targetId: 'd08-practise', minutes: 25),
        sittingAt(after(60), day: 11, targetId: 'd11-build', minutes: 90),
        sittingAt(after(599), day: 12, targetId: 'd12-build', stopped: 0),
      ],
      (_, cubit, _) {
        final PondReady(:days, :count, :minutes) = ready(cubit);
        expect(
          [for (final day in days) (day.day, day.title, day.minutes)],
          [(11, planDay(11).title, 90), (8, planDay(8).title, 45)],
        );
        expect(
          [for (final each in days.last.lotuses) each.lotus.targetId],
          ['d08-build', 'd08-practise'],
        );
        expect((count, minutes), (3, 135));
      },
    );
  });

  test('says how long and with which lamp', () {
    run(
      all: [
        sittingAt(ten),
        sittingAt(after(50), stopped: 19),
        sittingAt(after(80), minutes: 1),
        sittingAt(after(90), targetId: 'gone'),
        sittingAt(after(150), targetId: 'gone', stopped: 1),
      ],
      (_, cubit, _) => expect(words(cubit), [
        '45 minutes with $build',
        '19 of 45 minutes with $build',
        '1 minute with $build',
        '45 minutes',
        '1 of 45 minutes',
      ]),
    );
  });

  test('names come from the copy of a closed day, then from the plan', () {
    final copy = planDay(
      8,
      title: 'As it was',
      changes: {
        'targets': [
          {'id': 'd08-build', 'text': 'The old build', 'followsReading': false},
        ],
      },
    );
    run(
      all: [
        sittingAt(ten),
        sittingAt(after(60), targetId: 'd08-practise'),
      ],
      progress: begun(firstDay: 8, logs: {8: closedLog(8, on: 1, copy: copy)}),
      (_, cubit, _) {
        final practise = planDay(8).targets
            .singleWhere((target) => target.id == 'd08-practise')
            .text;
        expect(ready(cubit).days.single.title, 'As it was');
        expect(words(cubit), [
          '45 minutes with The old build',
          '45 minutes with $practise',
        ]);
      },
    );
  });

  test('a day that no plan knows still has its lotuses', () {
    run(all: [sittingAt(ten, day: 40)], (_, cubit, _) {
      expect(ready(cubit).days.single.title, isNull);
      expect(words(cubit), ['45 minutes']);
    });
  });

  test('closing and reopening the day changes no lotus', () {
    run(all: [sittingAt(ten)], (async, cubit, told) {
      final before = ready(cubit);
      for (final log in [closedLog(8, on: 1, copy: planDay(8)), null]) {
        journey.deliver(begun(firstDay: 8, logs: {8: ?log}));
        async.flushMicrotasks();
      }
      expect(cubit.state, before);
      expect(told, hasLength(1), reason: 'news that changes nothing is quiet');
    });
  });

  test('the one that opens grows each minute, and rests out of sight', () {
    run(all: [sittingAt(ten)], at: 0, (async, cubit, told) {
      void go(List<AppLifecycleState> states) =>
          states.forEach(binding.handleAppLifecycleStateChanged);

      expect(ready(cubit).days, isEmpty);
      async.elapse(const Duration(minutes: 1));
      expect(words(cubit), ['1 of 45 minutes with $build']);
      told.clear();
      async.elapse(const Duration(minutes: 3));
      expect(told, hasLength(3));
      go([AppLifecycleState.inactive, AppLifecycleState.hidden]);
      async.elapse(const Duration(minutes: 10));
      expect(told, hasLength(3));
      go([AppLifecycleState.inactive, AppLifecycleState.resumed]);
      async.flushMicrotasks();
      expect(words(cubit), ['14 of 45 minutes with $build']);
      async.elapse(const Duration(minutes: 31));
      expect(words(cubit), ['45 minutes with $build']);
      expect(ready(cubit).minutes, 45);
    });
  });

  test('fails only if nothing has been shown, and can try again', () {
    run(all: [sittingAt(ten)], (async, cubit, _) {
      final shown = cubit.state;
      sittings.fail();
      async.flushMicrotasks();
      expect(cubit.state, shown);
    });
    run((async, cubit, _) {
      async.flushMicrotasks();
      expect(cubit.state, const PondFailed());
      sittings.deliver([]);
      cubit.retry();
      async.flushMicrotasks();
      expect(ready(cubit).count, 0);
    });
  });
}
