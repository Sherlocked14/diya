import 'dart:io';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_repositories.dart';

typedef RawTables = Map<String, List<Map<String, Object?>>>;

/// Every table exactly as SQLite holds it, before Drift reads anything into it.
Future<RawTables> rawTables(AppDatabase db) async => {
  for (final table in db.allTables)
    table.actualTableName: [
      for (final row
          in await db
              .customSelect('SELECT * FROM "${table.actualTableName}"')
              .get())
        row.data,
    ],
};

/// The app's own ways to change what is stored, on [db].
class StoredJourney {
  new(this.db) {
    plan.deliver();
  }

  final AppDatabase db;
  final plan = FakePlanRepository();
  late final journey = JourneyRepositoryImpl(
    JourneyLocalDataSource(db),
    const PlanDayCodecImpl(),
  );
  late final goals = GoalsRepositoryImpl(GoalsLocalDataSource(db));
  late final closeDay = CloseDay(plan, journey);
  late final beginNextDay = BeginNextDay(plan, journey);
  late final reopenDay = ReopenDay(journey);

  /// Leaves something in every table. Days 4 to 6 are closed, with 5 begun
  /// early, and 6 is open again.
  Future<void> fill() async {
    var now = DateTime(2027, 1, 4, 20, 15, 30, 123, 456);
    await withClock(Clock(() => now), () async {
      await StartJourney(journey)(4);
      await journey.setLit(4, 'd04-build', lit: true);
      await journey.setRead(4, {'d04-read-1'}, read: true);
      await journey.saveNote(4, 'नोट\nاردو "quoted" \\ \u0000 end');
      await closeDay(day: 4, hours: 9, line: 'पहला दिन');
      await beginNextDay();
      now = DateTime(2027, 1, 5, 2);
      await closeDay(day: 5, hours: 8, line: '');
      now = DateTime(2027, 1, 6, 20);
      await closeDay(day: 6, hours: 7, line: 'Again');
      await reopenDay(6);
      await goals.add('Walk', GoalRepeat.daily, const AppDate(2027, 1, 4));
      await goals.add('Call home', GoalRepeat.once, const AppDate(2027, 1, 5));
      await goals.setTicked(1, const AppDate(2027, 1, 4), ticked: true);
      await goals.setTicked(2, const AppDate(2027, 1, 5), ticked: true);
      await goals.remove(1, const AppDate(2027, 1, 6));
    });
  }

  /// Does [steps] things that the app lets its owner do, chosen by [seed]. The
  /// clock mostly moves on, but is sometimes set back.
  Future<void> live(int seed, {int steps = 90}) async {
    final random = Random(seed);
    var now = DateTime(2027, 1, 1 + random.nextInt(300), random.nextInt(24));
    AppDate today() => AppDate.of(now);
    const texts = ['', 'It works.', 'हो गया।', 'ہو گیا۔', ' "\\\n\u{1F3AF} '];
    String text() => texts[random.nextInt(texts.length)];

    await withClock(Clock(() => now), () async {
      await StartJourney(journey)(1 + random.nextInt(23));
      for (var step = 0; step < steps; step++) {
        final isSetBack = random.nextInt(12) == 0;
        now = now.add(
          Duration(
            hours: isSetBack ? -random.nextInt(90) : random.nextInt(14),
            microseconds: random.nextInt(1000000),
          ),
        );
        final progress = (await journey.watch().first)!;
        final closed = progress.closedOn.keys.toList()..sort();
        final open = closed.isEmpty ? progress.firstDay : closed.last + 1;
        final day = 1 + random.nextInt(23);
        switch (random.nextInt(12)) {
          case 0 || 1 || 2:
            if (open > 23) break;
            await closeDay(day: open, hours: random.nextInt(17), line: text());
          case 3 || 4:
            await beginNextDay();
          case 5:
            if (closed.isNotEmpty) await reopenDay(closed.last);
          case 6:
            await journey.setLit(day, 'target-$day', lit: random.nextBool());
          case 7:
            await journey.setRead(day, {
              'one-$day',
              'two-$day',
            }, read: random.nextBool());
          case 8:
            await journey.saveNote(day, text());
          case 9:
            await goals.add(
              'Goal $step',
              GoalRepeat.values[random.nextInt(2)],
              today(),
            );
          case final choice:
            final all = await goals.watch().first;
            if (all.isEmpty) break;
            final id = all[random.nextInt(all.length)].id;
            choice == 10
                ? await goals.setTicked(id, today(), ticked: random.nextBool())
                : await goals.remove(id, today());
        }
      }
    });
    if (random.nextBool()) {
      await db.customStatement(
        "UPDATE day_logs SET snapshot = '{\"cut' WHERE snapshot IS NOT NULL",
      );
    }
  }
}

/// Stands in for the share sheet and the file picker.
class FakeBackupExchange extends Fake implements BackupExchange {
  /// Everything that was shared.
  final List<File> shared = [];

  /// What sharing does after it is recorded.
  Future<void> Function() onShare = () async {};

  /// What the owner picks.
  Future<File?> Function() onPick = () async => null;

  int picks = 0;

  /// How often the copies made by picking were removed.
  int cleanUps = 0;

  @override
  Future<void> share(File file) {
    shared.add(file);
    return onShare();
  }

  @override
  Future<File?> pick() {
    picks++;
    return onPick();
  }

  @override
  Future<void> removePicked() async => cleanUps++;
}

/// Backups whose outcome the test decides.
class FakeBackupRepository extends Fake implements BackupRepository {
  int exports = 0;

  /// What [export] gives.
  Future<Result<File>> Function() onExport = () async =>
      Ok(File('/cache/backup/diya-backup-2027-01-06.json'));

  /// The files that were looked into.
  final List<File> checks = [];

  /// What [check] gives.
  Future<Result<Backup>> Function() onCheck = () async => Ok(backupOf());

  @override
  Future<Result<File>> export() {
    exports++;
    return onExport();
  }

  @override
  Future<Result<Backup>> check(File file) {
    checks.add(file);
    return onCheck();
  }
}

/// A backup made on 10 January 2027, with nothing in it to restore.
Backup backupOf({int daysClosed = 2, int hours = 17}) => Backup(
  madeOn: const AppDate(2027, 1, 10),
  daysClosed: daysClosed,
  hours: hours,
  tables: const {},
);
