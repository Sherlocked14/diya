import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  /// Runs [body] with a cubit made at [start]. Moving `now` moves only the
  /// phone's clock, not the timers.
  void run(
    DateTime start,
    void Function(FakeAsync async, MomentCubit cubit, List<Moment> emitted)
    body, {
    DateTime Function()? now,
  }) {
    fakeAsync((async) {
      void go() {
        final cubit = MomentCubit();
        final emitted = <Moment>[];
        final listening = cubit.stream.listen(emitted.add);
        body(async, cubit, emitted);
        unawaited(listening.cancel());
        unawaited(cubit.close());
        async.flushMicrotasks();
      }

      now == null ? go() : withClock(Clock(now), go);
    }, initialTime: start);
  }

  void leave() {
    [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(binding.handleAppLifecycleStateChanged);
  }

  void comeBack() {
    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(binding.handleAppLifecycleStateChanged);
  }

  test('it starts with the current moment', () {
    run(DateTime(2027, 1, 5, 1, 30), (async, cubit, emitted) {
      expect(cubit.state, const Moment(Prahar.malkauns, AppDate(2027, 1, 4)));
    });
  });

  test('the moment changes at 4 am', () {
    run(DateTime(2027, 1, 5, 3, 59), (async, cubit, emitted) {
      expect(cubit.state.today, const AppDate(2027, 1, 4));

      async.elapse(const Duration(minutes: 1));

      expect(emitted, const [Moment(Prahar.lalit, AppDate(2027, 1, 5))]);
    });
  });

  test('the moment changes with the prahar', () {
    run(DateTime(2027, 1, 5, 8, 59), (async, cubit, emitted) {
      async.elapse(const Duration(minutes: 1));

      expect(emitted, const [Moment(Prahar.todi, AppDate(2027, 1, 5))]);
    });
  });

  test('nothing is emitted while the moment stays the same', () {
    run(DateTime(2027, 1, 5, 9), (async, cubit, emitted) {
      async.elapse(const Duration(hours: 2, minutes: 59));
      cubit.refresh();
      async.flushMicrotasks();

      expect(emitted, isEmpty);
    });
  });

  test('coming back to the front checks the time at once', () {
    var now = DateTime(2027, 1, 5, 22);
    run(now, now: () => now, (async, cubit, emitted) {
      leave();
      now = DateTime(2027, 1, 6, 7);
      comeBack();
      async.flushMicrotasks();

      expect(emitted, const [Moment(Prahar.bhairav, AppDate(2027, 1, 6))]);
    });
  });

  test('a clock moved backwards is followed too', () {
    var now = DateTime(2027, 1, 5, 10);
    run(now, now: () => now, (async, cubit, emitted) {
      now = DateTime(2027, 1, 3, 10);
      async.elapse(const Duration(minutes: 1));

      expect(emitted, const [Moment(Prahar.todi, AppDate(2027, 1, 3))]);
    });
  });

  test('closing releases the timer and the lifecycle listener', () {
    final released = <Object>[];
    void onEvent(ObjectEvent event) {
      if (event is ObjectDisposed) released.add(event.object);
    }

    FlutterMemoryAllocations.instance.addListener(onEvent);
    addTearDown(
      () => FlutterMemoryAllocations.instance.removeListener(onEvent),
    );

    var now = DateTime(2027, 1, 5, 10);
    run(now, now: () => now, (async, cubit, emitted) {
      expect(async.periodicTimerCount, 1);

      unawaited(cubit.close());
      async.flushMicrotasks();

      expect(async.pendingTimers, isEmpty);
      expect(released.whereType<AppLifecycleListener>(), hasLength(1));

      now = DateTime(2027, 1, 6, 7);
      cubit.refresh();
      expect(cubit.state.today, const AppDate(2027, 1, 5));
    });
  });
}
