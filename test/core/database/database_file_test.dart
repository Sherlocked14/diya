import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/datasources/sitting_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/data/repositories/sitting_repository_impl.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/database.dart';
import '../../helpers/plan_days.dart';

void main() {
  late File file;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_database');
    addTearDown(() => folder.deleteSync(recursive: true));
    file = File('${folder.path}/diya.sqlite');
  });

  JourneyRepository journeyIn(AppDatabase db) => JourneyRepositoryImpl(
    JourneyLocalDataSource(db),
    const PlanDayCodecImpl(),
  );
  GoalsRepository goalsIn(AppDatabase db) =>
      GoalsRepositoryImpl(GoalsLocalDataSource(db));

  test('everything is still there after the app is closed', () async {
    const today = AppDate(2027, 1, 5);
    final day8 = planDay(8);
    final before = AppDatabase(NativeDatabase(file));
    final journey = journeyIn(before);
    await journey.start(firstDay: 4, on: const AppDate(2027, 1, 1));
    await journey.setLit(8, 'd08-build', lit: true);
    await journey.setRead(8, {day8.reading.first.id}, read: true);
    await journey.saveNote(8, 'नोट');
    await journey.close(day: day8, hours: 9, line: 'Hard day', on: today);
    await journey.beginEarly(9);
    final goals = goalsIn(before);
    await goals.add('Walk', GoalRepeat.daily, today);
    await goals.setTicked(1, today, ticked: true);
    final storedJourney = await journey.watch().first;
    final storedGoals = await goals.watch().first;
    await before.close();

    final after = AppDatabase(NativeDatabase(file));
    addTearDown(after.close);

    expect(storedJourney!.logs[8]!.snapshot, day8);
    expect(await journeyIn(after).watch().first, storedJourney);
    expect(storedGoals.single.tickedOn, {today});
    expect(await goalsIn(after).watch().first, storedGoals);
    // SQLite forgets this setting each time a file is opened.
    await expectLater(
      goalsIn(after).setTicked(9, today, ticked: true),
      throwsMessage('FOREIGN KEY constraint failed'),
    );
  });

  test('a first launch that is cut short leaves nothing, and can be finished '
      'later', () async {
    // Stands in the way of the last thing that is made.
    final first = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) => raw.execute('CREATE TABLE one_unstopped_sitting (x)'),
      ),
    );
    await expectLater(
      first.select(first.sittings).get(),
      throwsMessage('one_unstopped_sitting'),
    );
    await first.close();

    late final Iterable<Object?> left;
    final second = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute('DROP TABLE one_unstopped_sitting');
          left = raw.select('SELECT name FROM sqlite_master').toList();
        },
      ),
    );
    addTearDown(second.close);
    expect(await second.select(second.sittings).get(), isEmpty);
    expect(left, isEmpty);
  });

  test('a sitting goes on while the app is closed', () async {
    SittingRepository sittingsIn(AppDatabase db) =>
        SittingRepositoryImpl(SittingLocalDataSource(db));
    final ten = DateTime(2027, 1, 8, 10);
    final before = AppDatabase(NativeDatabase(file));
    await withClock(
      Clock.fixed(ten),
      () => sittingsIn(before).begin(
        day: 8,
        targetId: 'd08-build',
        length: const Duration(minutes: 45),
      ),
    );
    await before.close();

    final after = AppDatabase(NativeDatabase(file));
    addTearDown(after.close);
    final sitting = (await sittingsIn(after).watch().first).single;

    const twenty = Duration(minutes: 20);
    expect(sitting.isRunningAt(ten.add(twenty)), isTrue);
    expect(sitting.timeAt(ten.add(twenty)), twenty);
  });
}
