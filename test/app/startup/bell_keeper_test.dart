import 'package:clock/clock.dart';
import 'package:diya/app/startup/bell_keeper.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bell.dart';
import '../../helpers/fake_repositories.dart';
import '../../helpers/fake_sitting_repository.dart';
import '../../helpers/plan_days.dart';
import '../../helpers/plan_json.dart';

void main() {
  final ten = DateTime(2027, 1, 8, 10);
  DateTime at(int minute) => ten.add(Duration(minutes: minute));

  late FakePlanRepository plan;
  late FakeSittingRepository sittings;
  late FakeBell bell;
  late DateTime now;

  setUp(() {
    plan = FakePlanRepository()..deliver();
    sittings = FakeSittingRepository();
    bell = FakeBell();
    now = ten;
  });

  Future<T> atNow<T>(Future<T> Function() run) =>
      withClock(Clock(() => now), run);

  /// Keeps the bell, and lets go of it when the test ends.
  Future<BellKeeper> keep() => atNow(() async {
    final keeper = BellKeeper(sittings, plan, bell);
    addTearDown(keeper.dispose);
    await pumpEventQueue();
    return keeper;
  });

  Future<void> deliver(List<Sitting> all) => atNow(() async {
    sittings.deliver(all);
    await pumpEventQueue();
  });

  BellRing ring(
    DateTime time, {
    String text = '45 minutes with Build SyncKit',
    String targetId = 'd08-build',
  }) => (
    time: time,
    title: 'The lotus is open',
    text: text,
    place: (day: 8, targetId: targetId),
  );

  Plan renamed(String text) {
    final targets = [
      for (final target in objects(objects(planJson(), 'days')[7], 'targets'))
        {...target, if (target['id'] == 'd08-build') 'text': text},
    ];
    return planWith(planDay(8, changes: {'targets': targets}));
  }

  test('one that runs sets the bell', () async {
    await keep();
    expect(bell.calls, isEmpty);
    await deliver([sittingAt(ten)]);
    expect(bell.calls, [ring(at(45))]);
  });

  test('without a sitting there is none', () async {
    sittings.deliver([]);
    await keep();
    expect(bell.calls, ['cancel']);
  });

  test('pausing cancels it, and going on sets it again', () async {
    await keep();
    await deliver([sittingAt(ten)]);
    now = at(19);
    await deliver([sittingAt(ten, stopped: 19)]);
    expect(bell.calls.last, 'cancel');

    now = at(60);
    await deliver([sittingAt(ten, stopped: 19), sittingAt(at(60), before: 19)]);
    expect(bell.calls, [ring(at(45)), 'cancel', ring(at(86))]);
  });

  test('what has rung stays to be seen', () async {
    await keep();
    await deliver([sittingAt(ten)]);
    now = at(45);
    await deliver([sittingAt(ten)]);
    await atNow(() async => plan.deliver(renamed('Another name')));
    expect(bell.calls, [ring(at(45))]);
  });

  test("another lamp's lotus takes its place", () async {
    await keep();
    await deliver([sittingAt(ten)]);
    now = at(5);
    await deliver([
      sittingAt(ten, stopped: 5),
      sittingAt(at(5), targetId: 'd08-practise', minutes: 25),
    ]);
    expect(bell.calls, hasLength(2));
    expect(bell.set!.time, at(30));
    expect(bell.set!.place, (day: 8, targetId: 'd08-practise'));
  });

  test('news that changes nothing does nothing', () async {
    await keep();
    await deliver([sittingAt(ten)]);
    now = at(1);
    await deliver([sittingAt(ten)]);
    await atNow(() async => plan.deliver());
    expect(bell.calls, hasLength(1));
  });

  test('a new plan gives it the new name', () async {
    await keep();
    await deliver([sittingAt(ten)]);
    await atNow(() async => plan.deliver(renamed('Build it twice')));
    expect(
      bell.calls.last,
      ring(at(45), text: '45 minutes with Build it twice'),
    );
  });

  test('a lamp that the plan has lost is not named', () async {
    await keep();
    await deliver([sittingAt(ten, targetId: 'gone', minutes: 1)]);
    expect(bell.calls, [ring(at(1), text: '1 minute', targetId: 'gone')]);
  });

  test("it follows the phone's clock when that is moved back", () async {
    await keep();
    now = at(-60);
    await deliver([sittingAt(ten)]);
    expect(bell.calls, [ring(at(45))]);
  });

  test('sittings that cannot be read leave it as it is', () async {
    await keep();
    await deliver([sittingAt(ten)]);
    sittings.fail();
    plan.fail();
    await pumpEventQueue();
    expect(bell.calls, hasLength(1));
  });

  test('closing Diya leaves it to ring', () async {
    final keeper = await keep();
    await deliver([sittingAt(ten)]);
    keeper.dispose();
    await pumpEventQueue();
    expect(bell.calls, [ring(at(45))]);
    expect(sittings.listeners, 0);
    expect(plan.listeners, 0);
  });
}
