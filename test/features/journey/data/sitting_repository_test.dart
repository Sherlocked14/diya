import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/datasources/sitting_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/data/repositories/sitting_repository_impl.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/database.dart';
import '../../../helpers/plan_days.dart';

const _build = 'd08-build';
const _practise = 'd08-practise';

void main() {
  final ten = DateTime(2027, 1, 8, 10);

  late AppDatabase db;
  late SittingRepository repo;
  late JourneyRepository journey;

  setUp(() async {
    db = memoryDatabase();
    repo = SittingRepositoryImpl(SittingLocalDataSource(db));
    journey = JourneyRepositoryImpl(
      JourneyLocalDataSource(db),
      const PlanDayCodecImpl(),
    );
    await journey.start(firstDay: 7, on: const AppDate(2027, 1, 7));
  });

  DateTime at(int minute, [int second = 0]) =>
      ten.add(Duration(minutes: minute, seconds: second));
  Future<void> doAt(DateTime time, Future<void> Function() act) =>
      withClock(Clock.fixed(time), act);

  Future<void> begin(DateTime time, String lamp, {int minutes = 45}) => doAt(
    time,
    () => repo.begin(
      day: 8,
      targetId: lamp,
      length: Duration(minutes: minutes),
    ),
  );
  Future<void> goOn(DateTime time, String lamp) =>
      doAt(time, () => repo.goOn(day: 8, targetId: lamp));
  Future<void> pause(DateTime time) => doAt(time, repo.pause);

  Future<List<Sitting>> all() => repo.watch().first;

  Sitting sitting(
    String lamp, {
    required DateTime began,
    DateTime? stopped,
    int before = 0,
  }) => Sitting(
    day: 8,
    targetId: lamp,
    beganAt: began,
    length: const Duration(minutes: 45),
    before: Duration(minutes: before),
    stoppedAt: stopped,
  );

  test('there are none at first', () async {
    expect(await all(), isEmpty);
  });

  group('beginning', () {
    test('a sitting is kept as it was begun', () async {
      await begin(ten, _build);
      expect(await all(), [sitting(_build, began: ten)]);
    });

    test('another stops the first', () async {
      await begin(ten, _build);
      await begin(at(20), _practise);
      expect(await all(), [
        sitting(_build, began: ten, stopped: at(20)),
        sitting(_practise, began: at(20)),
      ]);
    });

    test('another leaves the length of one that ended by itself', () async {
      await begin(ten, _build);
      await begin(at(300), _practise);
      expect((await all()).first.stoppedAt, at(45));
    });

    test('another in the first minute leaves nothing of the first', () async {
      await begin(ten, _build);
      await begin(at(0, 59), _practise);
      expect(await all(), [sitting(_practise, began: at(0, 59))]);
    });

    test('is refused with a length that cannot be, and changes '
        'nothing', () async {
      await begin(ten, _build);
      for (final minutes in [0, 241]) {
        await expectLater(
          begin(at(10), _practise, minutes: minutes),
          throwsCheckFailure,
        );
      }
      expect(await all(), [sitting(_build, began: ten)]);
    });

    test('changes nothing if it fails halfway', () async {
      await begin(ten, _build);
      await failOn(db, 'BEFORE INSERT ON sittings');
      await expectLater(begin(at(10), _practise), throwsMessage('broken'));
      expect(await all(), [sitting(_build, began: ten)]);
    });
  });

  group('pausing', () {
    test('stops the one that runs', () async {
      await begin(ten, _build);
      await pause(at(30));
      expect(await all(), [sitting(_build, began: ten, stopped: at(30))]);
    });

    test('leaves the length of one that ended by itself', () async {
      await begin(ten, _build);
      await pause(at(300));
      expect((await all()).single.stoppedAt, at(45));
    });

    test('in the first minute leaves nothing', () async {
      await begin(ten, _build);
      await pause(at(0, 59));
      expect(await all(), isEmpty);

      await begin(ten, _build);
      await pause(at(1));
      expect(await all(), hasLength(1));
    });

    test('with nothing running changes nothing', () async {
      await pause(ten);
      await begin(ten, _build);
      await pause(at(30));
      await pause(at(40));
      expect((await all()).single.stoppedAt, at(30));
    });
  });

  group('going on', () {
    setUp(() async {
      await begin(ten, _build);
      await pause(at(30));
    });

    test('takes over the length and what was done', () async {
      await goOn(at(90), _build);
      final sittings = await all();
      expect(sittings, [
        sitting(_build, began: ten, stopped: at(30)),
        sitting(_build, began: at(90), before: 30),
      ]);
      expect(
        timeKept(sittings, day: 8, now: at(90)),
        const Duration(minutes: 30),
      );
      expect(sittings.last.isDoneAt(at(105)), isTrue);
    });

    test('twice adds one', () async {
      await Future.wait([goOn(at(90), _build), goOn(at(90), _build)]);
      await goOn(at(95), _build);
      expect(await all(), hasLength(2));
      expect((await all()).last.beganAt, at(90));
    });

    test('is possible after another lamp', () async {
      await begin(at(31), _practise);
      await goOn(at(50), _build);
      final sittings = await all();
      expect(sittings[1].stoppedAt, at(50));
      expect(sittings.last, sitting(_build, began: at(50), before: 30));
    });

    test('and pausing at once loses nothing', () async {
      await goOn(at(90), _build);
      await pause(at(90, 10));
      await goOn(at(100), _build);
      expect(await all(), hasLength(3));
      expect(
        (await all()).last.before,
        const Duration(minutes: 30, seconds: 10),
      );
    });

    test('does nothing for the same lamp on another day', () async {
      await doAt(at(90), () => repo.goOn(day: 9, targetId: _build));
      expect(await all(), hasLength(1));
    });

    test('does nothing for a lamp without a sitting', () async {
      await goOn(at(90), _practise);
      expect(await all(), hasLength(1));
    });

    test('does nothing for one that is done', () async {
      await goOn(at(90), _build);
      await goOn(at(300), _build);
      expect(await all(), hasLength(2));
      await pause(at(300));
      await goOn(at(301), _build);
      expect(await all(), hasLength(2));
    });
  });

  group('a clock that was moved back', () {
    test('leaves nothing of a new sitting', () async {
      await begin(ten, _build);
      await begin(at(-60), _practise);
      expect(await all(), [sitting(_practise, began: at(-60))]);
    });

    test('takes nothing from one that went on', () async {
      await begin(ten, _build);
      await pause(at(30));
      await goOn(at(90), _build);
      await pause(at(-60));
      final last = (await all()).last;
      expect(last.stoppedAt, at(90));
      expect(last.progressAt(at(-60)), const Duration(minutes: 30));
    });
  });

  test('a closed day takes no sitting, and another day keeps its '
      'own', () async {
    final day7 = planDay(7);
    Future<void> on7() => repo.begin(
      day: 7,
      targetId: 'd07-build',
      length: const Duration(minutes: 45),
    );
    await doAt(ten, on7);
    await pause(at(30));
    await journey.close(
      day: day7,
      hours: 1,
      line: '',
      on: const AppDate(2027, 1, 7),
    );
    await begin(at(40), _build);
    final before = await all();

    await doAt(at(50), on7);
    await doAt(at(50), () => repo.goOn(day: 7, targetId: 'd07-build'));

    expect(await all(), before);
    expect(before.last.isRunningAt(at(50)), isTrue);
  });

  test('lighting a lamp leaves its time', () async {
    await begin(ten, _build);
    final before = await all();
    await journey.setLit(8, _build, lit: true);
    expect(await all(), before);
    await journey.setLit(8, _build, lit: false);
    expect(await all(), before);
  });

  test('every change is told once', () async {
    final seen = <int>[];
    final subscription = repo.watch().listen((all) => seen.add(all.length));
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    for (final act in [
      () => begin(ten, _build),
      () => begin(at(20), _practise),
      () => goOn(at(30), _build),
      () => pause(at(40)),
    ]) {
      await act();
      await pumpEventQueue();
    }
    expect(seen, [0, 1, 2, 3, 3]);
  });
}
