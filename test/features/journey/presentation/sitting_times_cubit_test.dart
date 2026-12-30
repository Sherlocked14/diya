import 'dart:async';

import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_times_cubit.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_sitting_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ten = DateTime(2027, 1, 1, 10);
  const build = (day: 8, targetId: 'd08-build');
  const practise = (day: 8, targetId: 'd08-practise');

  late FakeSittingRepository sittings;
  setUp(() => sittings = FakeSittingRepository());

  /// Runs [body] with a cubit made [after] ten. Every new state is added to
  /// `told`.
  void run(
    Duration after,
    List<Sitting>? all,
    void Function(
      FakeAsync async,
      SittingTimesCubit cubit,
      List<Map<Object, LampTime>> told,
    )
    body,
  ) => fakeAsync((async) {
    if (all != null) sittings.deliver(all);
    final cubit = SittingTimesCubit(sittings);
    final told = <Map<Object, LampTime>>[];
    cubit.stream.listen(told.add);
    async.flushMicrotasks();
    body(async, cubit, told);
    unawaited(cubit.close());
    async.flushMicrotasks();
    expect(async.pendingTimers, isEmpty);
    expect(sittings.listeners, 0);
  }, initialTime: ten.add(after));

  test('knows no time until there is some', () {
    run(Duration.zero, null, (_, cubit, _) => expect(cubit.state, isEmpty));
    run(Duration.zero, [], (_, cubit, _) => expect(cubit.state, isEmpty));
  });

  test('says what is left of the one that opens, and what others kept', () {
    run(
      const Duration(hours: 2),
      [
        sittingAt(ten),
        sittingAt(ten.add(const Duration(minutes: 50)), stopped: 35),
        sittingAt(
          ten.add(const Duration(minutes: 101)),
          targetId: 'd08-practise',
        ),
      ],
      (_, cubit, _) => expect(cubit.state, {
        build: (minutes: 80, isLeft: false),
        practise: (minutes: 26, isLeft: true),
      }),
    );
  });

  test('keeps the days apart', () {
    run(
      const Duration(hours: 2),
      [sittingAt(ten), sittingAt(ten, day: 9, stopped: 5)],
      (_, cubit, _) => expect(cubit.state, {
        build: (minutes: 45, isLeft: false),
        (day: 9, targetId: 'd08-build'): (minutes: 5, isLeft: false),
      }),
    );
  });

  test('less than a minute is no time yet', () {
    run(const Duration(seconds: 30), [
      sittingAt(ten, stopped: 0),
    ], (_, cubit, _) => expect(cubit.state, isEmpty));
  });

  test('tells only when a row changes', () {
    run(const Duration(minutes: 19), [sittingAt(ten)], (async, cubit, told) {
      told.clear();
      async.elapse(const Duration(seconds: 59));
      sittings.deliver([sittingAt(ten)]);
      async.flushMicrotasks();
      expect(told, isEmpty);
      async.elapse(const Duration(seconds: 1));
      expect(told, [
        {build: (minutes: 25, isLeft: true)},
      ]);
      async.elapse(const Duration(minutes: 25));
      expect(cubit.state, {build: (minutes: 45, isLeft: false)});
    });
  });

  test('keeps what it knew when the sittings cannot be read', () {
    run(const Duration(hours: 1), [sittingAt(ten)], (async, cubit, _) {
      sittings.fail();
      async.flushMicrotasks();
      expect(cubit.state, {build: (minutes: 45, isLeft: false)});
    });
  });
}
