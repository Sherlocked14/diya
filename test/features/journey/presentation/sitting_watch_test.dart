import 'package:clock/clock.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_watch.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_sitting_repository.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final ten = DateTime(2027, 1, 8, 10);

  late FakeSittingRepository sittings;
  setUp(() => sittings = FakeSittingRepository());

  /// Runs [body] with a watch made at [start]. Each time it tells, the minutes
  /// left are added to `told`. Moving `now` moves only the phone's clock.
  void run(
    DateTime start,
    void Function(FakeAsync async, SittingWatch watch, List<int?> told) body, {
    DateTime Function()? now,
    bool closeAfter = true,
  }) {
    fakeAsync((async) {
      void go() {
        final told = <int?>[];
        final watch = SittingWatch(
          sittings,
          onChange: (all) => told.add(
            all.isEmpty ? null : all.last.minutesLeftAt(clock.now()),
          ),
          onError: (_, _) => told.add(-1),
        );
        async.flushMicrotasks();
        body(async, watch, told);
        if (closeAfter) watch.close();
      }

      now == null ? go() : withClock(Clock(now), go);
    }, initialTime: start);
  }

  void leave() => [
    AppLifecycleState.resumed,
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(binding.handleAppLifecycleStateChanged);

  void comeBack() => [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(binding.handleAppLifecycleStateChanged);

  const second = Duration(seconds: 1);

  test('tells again when a minute is lost', () {
    sittings.deliver([sittingAt(ten)]);
    run(ten.add(second * 20), (async, watch, told) {
      expect(told, [45]);
      async.elapse(second * 39);
      expect(told, [45]);
      async.elapse(second);
      expect(told, [45, 44]);
      async.elapse(second * 60);
      expect(told, [45, 44, 43]);
    });
  });

  test('tells at the very end, then rests', () {
    sittings.deliver([sittingAt(ten)]);
    run(ten.add(second * 44 * 60), (async, watch, told) {
      async.elapse(second * 60);
      expect(told, [1, 0]);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('nothing running, no timer', () {
    for (final all in <List<Sitting>>[
      [],
      [sittingAt(ten, stopped: 5)],
    ]) {
      sittings.deliver(all);
      run(ten.add(second * 600), (async, watch, told) {
        expect(told, hasLength(1));
        expect(async.pendingTimers, isEmpty);
      });
    }
  });

  test('a new sitting replaces the wait for the old one', () {
    sittings.deliver([sittingAt(ten)]);
    run(ten.add(second * 20), (async, watch, told) {
      sittings.deliver([sittingAt(ten.add(second * 20), minutes: 15)]);
      async.flushMicrotasks();
      expect(told, [45, 15]);
      expect(async.pendingTimers, hasLength(1));
      async.elapse(second * 60);
      expect(told, [45, 15, 14]);
    });
  });

  test('stands still in the background and tells at once on return', () {
    sittings.deliver([sittingAt(ten)]);
    run(ten, (async, watch, told) {
      leave();
      expect(async.pendingTimers, isEmpty);
      async.elapse(const Duration(hours: 3));
      expect(told, [45]);
      comeBack();
      expect(told, [45, 0]);
    });
  });

  test('a change in the background starts no timer', () {
    run(ten, (async, watch, told) {
      leave();
      sittings.deliver([sittingAt(ten)]);
      async.flushMicrotasks();
      expect(told, [45]);
      expect(async.pendingTimers, isEmpty);
      comeBack();
      expect(async.pendingTimers, hasLength(1));
    });
  });

  test('a clock moved back does not silence it', () {
    var now = ten.add(second * 600);
    sittings.deliver([sittingAt(ten)]);
    run(now, now: () => now, (async, watch, told) {
      now = ten.subtract(const Duration(hours: 1));
      async.elapse(second * 60);
      expect(told, [35, 45]);
      async.elapse(second * 60);
      expect(told, [35, 45, 45]);
    });
  });

  test('says when the sittings cannot be read', () {
    sittings.fail();
    run(ten, (async, watch, told) => expect(told, [-1]));
  });

  test('closing it leaves nothing behind', () {
    final released = <Object>[];
    void onEvent(ObjectEvent event) {
      if (event is ObjectDisposed) released.add(event.object);
    }

    FlutterMemoryAllocations.instance.addListener(onEvent);
    addTearDown(
      () => FlutterMemoryAllocations.instance.removeListener(onEvent),
    );
    sittings.deliver([sittingAt(ten)]);
    run(ten, closeAfter: false, (async, watch, told) {
      watch.close();
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
      expect(sittings.listeners, 0);
      expect(released.whereType<AppLifecycleListener>(), hasLength(1));
    });
  });
}
