import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/datasources/sitting_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/data/repositories/sitting_repository_impl.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/database.dart';
import '../../../helpers/plan_days.dart';

void main() {
  final day8 = planDay(8);
  final day9 = planDay(9);
  final changedDay8 = planDay(8, title: 'Changed');
  final allRead8 = {for (final item in day8.reading) item.id};

  late AppDatabase db;
  late JourneyRepository repo;

  AppDate jan(int day) => AppDate(2027, 1, day);

  setUp(() {
    db = memoryDatabase();
    repo = JourneyRepositoryImpl(
      JourneyLocalDataSource(db),
      const PlanDayCodecImpl(),
    );
  });

  Future<JourneyProgress> progress() async => (await repo.watch().first)!;
  Future<DayLog> log(int day) async => (await progress()).logs[day]!;
  Future<void> close8({int hours = 8, String line = 'Done', AppDate? on}) =>
      repo.close(day: day8, hours: hours, line: line, on: on ?? jan(5));

  group('starting', () {
    test('nothing is stored before the journey starts', () async {
      expect(await repo.watch().first, isNull);
    });

    test('a new journey is empty', () async {
      await repo.start(firstDay: 4, on: jan(1));
      expect(
        await progress(),
        JourneyProgress(
          startedOn: jan(1),
          firstDay: 4,
          logs: const {},
          begunEarly: const {},
          litTargets: const {},
          readItems: const {},
          notes: const {},
        ),
      );
    });

    test('starting twice keeps the first start', () async {
      await repo.start(firstDay: 4, on: jan(1));
      await repo.start(firstDay: 9, on: jan(2));
      final p = await progress();
      expect(p.firstDay, 4);
      expect(p.startedOn, jan(1));
    });

    test('two starts at the same moment leave one', () async {
      await Future.wait([
        repo.start(firstDay: 4, on: jan(1)),
        repo.start(firstDay: 9, on: jan(2)),
      ]);
      expect(await db.select(db.journey).get(), hasLength(1));
      expect((await progress()).firstDay, 4);
    });

    test('a listener from before the start is told of it', () async {
      final firstDays = <int?>[];
      final subscription = repo.watch().listen(
        (p) => firstDays.add(p?.firstDay),
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      await repo.start(firstDay: 4, on: jan(1));
      await pumpEventQueue();
      expect(firstDays, [null, 4]);
    });

    test('a first day outside the plan is refused, not ignored', () async {
      await expectLater(
        repo.start(firstDay: 24, on: jan(1)),
        throwsCheckFailure,
      );
      expect(await repo.watch().first, isNull);
    });
  });

  group('once started', () {
    setUp(() => repo.start(firstDay: 4, on: jan(1)));

    group('lamps, reading and notes', () {
      test('a lamp lights and goes out', () async {
        await repo.setLit(8, 'd08-build', lit: true);
        await repo.setLit(8, 'd08-push', lit: true);
        await repo.setLit(9, 'd08-build', lit: true);
        await repo.setLit(8, 'd08-build', lit: false);
        expect((await progress()).litTargets, {
          8: {'d08-push'},
          9: {'d08-build'},
        });
      });

      test('lighting a lamp again keeps the first time', () async {
        for (final hour in [10, 11]) {
          await withClock(
            Clock.fixed(DateTime(2027, 1, 5, hour)),
            () => repo.setLit(8, 'd08-build', lit: true),
          );
        }
        final row = await db.select(db.litTargets).getSingle();
        expect(row.litAt.isAtSameMomentAs(DateTime(2027, 1, 5, 10)), isTrue);
      });

      test('reading items are ticked and unticked together', () async {
        await withClock(
          Clock.fixed(DateTime(2027, 1, 5, 10)),
          () => repo.setRead(8, {'a', 'b', 'c'}, read: true),
        );
        await repo.setRead(8, {'c'}, read: true);
        await repo.setRead(9, {'a'}, read: true);
        await repo.setRead(8, {'a', 'b'}, read: false);

        expect((await progress()).readItems, {
          8: {'c'},
          9: {'a'},
        });
        final rows = await db.select(db.readItems).get();
        expect(
          rows
              .singleWhere((row) => row.day == 8)
              .readAt
              .isAtSameMomentAs(DateTime(2027, 1, 5, 10)),
          isTrue,
        );
      });

      test('a note is replaced by the next one', () async {
        await repo.saveNote(8, 'one');
        await repo.saveNote(9, 'other');
        await repo.saveNote(8, 'two');
        expect((await progress()).notes, {8: 'two', 9: 'other'});
      });

      test('a closed day changes only its notes', () async {
        await repo.setLit(8, 'd08-build', lit: true);
        await repo.setRead(8, {'a'}, read: true);
        await close8();

        await repo.setLit(8, 'd08-build', lit: false);
        await repo.setLit(8, 'd08-push', lit: true);
        await repo.setRead(8, {'a'}, read: false);
        await repo.setRead(8, {'b'}, read: true);
        await repo.saveNote(8, 'later');

        final p = await progress();
        expect(p.litTargets[8], {'d08-build'});
        expect(p.readItems[8], {'a'});
        expect(p.notes[8], 'later');
      });

      test('a reopened day can change again', () async {
        await close8();
        await repo.reopen(8);
        await repo.setLit(8, 'd08-push', lit: true);
        await repo.setRead(8, {'b'}, read: true);
        final p = await progress();
        expect(p.litTargets[8], {'d08-push'});
        expect(p.readItems[8], {'b'});
      });
    });

    group('closing', () {
      test('closing keeps the day as it was', () async {
        await close8();
        final closed = await log(8);
        expect(closed.snapshot, day8);
        expect(closed.closedOn, jan(5));
        expect(closed.hours, 8);
        expect(closed.line, 'Done');
        expect(closed.unlit, contains('d08-push'));
      });

      test('the closing time comes from the clock, stored as text', () async {
        final now = DateTime(2027, 1, 6, 1, 30);
        await withClock(Clock.fixed(now), close8);

        final row = await db.select(db.dayLogs).getSingle();
        expect(row.closedAt!.isAtSameMomentAs(now), isTrue);
        final raw = await db
            .customSelect('SELECT typeof(closed_at) AS type FROM day_logs')
            .getSingle();
        expect(raw.read<String>('type'), 'text');
      });

      test('the first close wins', () async {
        await withClock(Clock.fixed(DateTime(2027, 1, 5, 20)), close8);
        final before = await db.select(db.dayLogs).getSingle();

        await repo.close(day: changedDay8, hours: 3, line: 'Again', on: jan(6));

        expect(await db.select(db.dayLogs).getSingle(), before);
      });

      test('two closes at the same moment keep the first', () async {
        await Future.wait([
          close8(line: 'First'),
          close8(line: 'Second', hours: 2, on: jan(6)),
        ]);
        final closed = await log(8);
        expect(closed.line, 'First');
        expect(closed.hours, 8);
        expect(closed.closedOn, jan(5));
      });

      test('stops the sitting that runs, also of another day', () async {
        for (final day in [8, 9]) {
          final sittings = SittingRepositoryImpl(SittingLocalDataSource(db));
          await withClock(
            Clock.fixed(DateTime(2027, 1, 5, 10)),
            () => sittings.begin(
              day: day,
              targetId: 'build',
              length: const Duration(minutes: 45),
            ),
          );
          await withClock(Clock.fixed(DateTime(2027, 1, 5, 10, 20)), close8);
          final stopped = (await sittings.watch().first).last;
          expect(stopped.stoppedAt, DateTime(2027, 1, 5, 10, 20));
          await repo.reopen(8);
          expect((await sittings.watch().first).last, stopped);
        }
      });

      test('closing again leaves a later sitting alone', () async {
        final sittings = SittingRepositoryImpl(SittingLocalDataSource(db));
        await close8();
        await sittings.begin(
          day: 9,
          targetId: 'd09-build',
          length: const Duration(minutes: 45),
        );
        await close8();
        expect((await sittings.watch().first).single.stoppedAt, isNull);
      });

      test('closing after reopening takes the new hours and line', () async {
        await close8();
        await repo.reopen(8);
        await close8(hours: 10, line: 'Better', on: jan(6));
        final closed = await log(8);
        expect(closed.hours, 10);
        expect(closed.line, 'Better');
        expect(closed.closedOn, jan(6));
        expect(closed.snapshot, day8);
      });

      test('values out of range are refused and nothing changes', () async {
        await repo.setLit(8, 'd08-build', lit: true);
        final before = await progress();
        await expectLater(close8(hours: 17), throwsCheckFailure);
        await expectLater(close8(line: 'x' * 121), throwsCheckFailure);
        expect(await progress(), before);
      });

      for (final (name, event) in [
        ('a new', 'AFTER INSERT ON day_logs'),
        ('a reopened', 'AFTER UPDATE ON day_logs'),
      ]) {
        test('a failure while closing $name day changes nothing', () async {
          await repo.setLit(8, 'd08-build', lit: true);
          if (name == 'a reopened') {
            await close8();
            await repo.reopen(8);
          }
          final before = await progress();
          await failOn(db, event);

          await expectLater(
            close8(hours: 2, line: 'Lost'),
            throwsMessage('broken'),
          );

          expect(await progress(), before);
        });
      }
    });

    group('lamps left unlit', () {
      test('are the targets that were not lit', () async {
        await repo.setRead(8, allRead8, read: true);
        await repo.setLit(8, 'd08-build', lit: true);
        await repo.setLit(8, 'd08-push', lit: true);
        // A lamp on another day says nothing about this one.
        await repo.setLit(9, 'd08-answer', lit: true);
        await close8();
        expect((await log(8)).unlit, {'d08-practise', 'd08-answer'});
      });

      test('include Read until every item is read', () async {
        await repo.setRead(8, {...allRead8}..remove(allRead8.last), read: true);
        // The list decides, whatever is stored for the lamp itself.
        await repo.setLit(8, 'd08-read', lit: true);
        await close8();
        expect((await log(8)).unlit, contains('d08-read'));
      });
    });

    group('reopening', () {
      test('reopening loses nothing', () async {
        await repo.setLit(8, 'd08-build', lit: true);
        await repo.setRead(8, {'a'}, read: true);
        await repo.saveNote(8, 'note');
        await close8(hours: 9, line: 'Hard day');
        await repo.beginEarly(9);
        await repo.setLit(9, 'd09-read', lit: true);
        await repo.reopen(8);
        final p = await progress();
        expect(p.logs[8]!.closedOn, isNull);
        expect(p.logs[8]!.snapshot, isNull);
        expect(p.logs[8]!.unlit, isEmpty);
        expect(p.logs[8]!.hours, 9);
        expect(p.logs[8]!.line, 'Hard day');
        expect(p.litTargets, {
          8: {'d08-build'},
          9: {'d09-read'},
        });
        expect(p.readItems[8], {'a'});
        expect(p.notes[8], 'note');
        expect(p.begunEarly, isEmpty);
        expect((await db.select(db.dayLogs).getSingle()).closedAt, isNull);
      });

      test('only later days stop being begun', () async {
        await repo.beginEarly(7);
        await repo.beginEarly(8);
        await close8();
        await repo.beginEarly(9);
        await repo.reopen(8);
        expect((await progress()).begunEarly, {7, 8});
      });

      test('other closed days stay closed', () async {
        await close8();
        await repo.close(day: day9, hours: 5, line: '', on: jan(6));
        await repo.reopen(9);
        final p = await progress();
        expect(p.logs[8]!.closedOn, jan(5));
        expect(p.logs[8]!.snapshot, day8);
        expect(p.logs[9]!.closedOn, isNull);
      });

      test('a day that is not closed is left alone', () async {
        await repo.beginEarly(9);
        final before = await progress();
        await repo.reopen(8);
        expect(await progress(), before);

        await close8();
        await repo.reopen(8);
        await repo.beginEarly(9);
        final reopened = await progress();
        await repo.reopen(8);
        expect(await progress(), reopened);
      });

      test('a failure in the middle changes nothing', () async {
        await close8();
        await repo.beginEarly(9);
        final before = await progress();
        await failOn(db, 'BEFORE DELETE ON begun_days');

        await expectLater(repo.reopen(8), throwsMessage('broken'));

        expect(await progress(), before);
      });
    });

    test('beginning a day early twice is harmless', () async {
      await repo.beginEarly(9);
      await repo.beginEarly(9);
      expect((await progress()).begunEarly, {9});
    });

    test('a damaged copy leaves the day closed and the rest intact', () async {
      await close8();
      await repo.close(day: day9, hours: 5, line: 'Fine', on: jan(6));
      await db.customStatement(
        "UPDATE day_logs SET snapshot = '{' WHERE day = 8",
      );

      final p = await progress();

      expect(p.logs[8]!.closedOn, jan(5));
      expect(p.logs[8]!.hours, 8);
      expect(p.logs[8]!.snapshot, isNull);
      expect(p.logs[8]!.unlit, isEmpty);
      expect(p.logs[9]!.snapshot, day9);
      await repo.setLit(8, 'd08-push', lit: true);
      expect((await progress()).litTargets, isEmpty);
    });

    group('watching', () {
      List<JourneyProgress?> collect(Stream<JourneyProgress?> stream) {
        final seen = <JourneyProgress?>[];
        final subscription = stream.listen(seen.add);
        addTearDown(subscription.cancel);
        return seen;
      }

      test('every kind of change arrives', () async {
        final seen = collect(repo.watch());
        await pumpEventQueue();
        final changes = [
          () => repo.setLit(8, 'd08-build', lit: true),
          () => repo.setRead(8, {'a'}, read: true),
          () => repo.saveNote(8, 'note'),
          close8,
          () => repo.beginEarly(9),
          () => repo.reopen(8),
        ];
        for (final (index, change) in changes.indexed) {
          await change();
          await pumpEventQueue();
          expect(seen, hasLength(index + 2));
        }
        expect(seen.last, await progress());
      });

      test('changes made together arrive together', () async {
        final seen = collect(repo.watch());
        await pumpEventQueue();
        await db.transaction(() async {
          await close8();
          await pumpEventQueue();
          await repo.beginEarly(9);
        });
        await pumpEventQueue();
        expect(seen, hasLength(2));
        expect(seen.last!.logs[8]!.snapshot, day8);
        expect(seen.last!.begunEarly, {9});
      });

      test('equal values are not repeated', () async {
        final seen = collect(repo.watch());
        await repo.saveNote(8, 'same');
        await pumpEventQueue();
        final count = seen.length;
        await repo.saveNote(8, 'same');
        await pumpEventQueue();
        expect(seen, hasLength(count));
      });

      test('several listeners share one stream', () async {
        final stream = repo.watch();
        final first = collect(stream);
        await pumpEventQueue();
        await repo.saveNote(8, 'a');
        await pumpEventQueue();
        final second = collect(stream);
        await pumpEventQueue();
        await repo.saveNote(8, 'b');
        await pumpEventQueue();
        expect(first.map((p) => p!.notes[8]), [null, 'a', 'b']);
        expect(second.map((p) => p!.notes[8]), ['a', 'b']);
      });
    });
  });
}
