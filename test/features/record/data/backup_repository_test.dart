import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/record/data/backup_repository_impl.dart';
import 'package:diya/features/record/data/models/backup_model.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/backup.dart';
import '../../../helpers/database.dart';

const _newer =
    'That backup was made by a newer version of Diya. Update the app first.';
const _foreign =
    'That is not a Diya backup. Choose a file whose name starts with '
    'diya-backup.';
const _damaged = 'That backup is damaged. Choose another one.';

typedef Json = Map<String, dynamic>;

void main() {
  late Directory folder;
  late AppDatabase db;
  late StoredJourney stored;
  late BackupRepository backups;

  BackupRepository repositoryOf(AppDatabase db) =>
      BackupRepositoryImpl(db, () => Future.syncValue(folder));

  setUp(() {
    folder = Directory.systemTemp.createTempSync('diya_backup');
    addTearDown(() => folder.deleteSync(recursive: true));
    db = memoryDatabase();
    stored = StoredJourney(db);
    backups = repositoryOf(db);
  });

  Future<File> exported([BackupRepository? from]) async =>
      switch (await (from ?? backups).export()) {
        Ok(value: final file) => file,
        Err(:final message) => fail(message),
      };

  Future<Backup> checked(File file) async =>
      switch (await backups.check(file)) {
        Ok(value: final backup) => backup,
        Err(:final message) => fail(message),
      };

  File fileWith(List<int> bytes) =>
      File('${folder.path}/picked.json')..writeAsBytesSync(bytes);

  /// What the app says about a file with [bytes], or null if it is good.
  Future<String?> problemWith(List<int> bytes) async {
    final before = await rawTables(db);
    final result = await backups.check(fileWith(bytes));
    expect(await rawTables(db), before);
    return switch (result) {
      Ok() => null,
      Err(:final message) => message,
    };
  }

  /// The same for a good backup after [change].
  Future<String?> problemAfter(void Function(Json json) change) async {
    final json = jsonDecode((await exported()).readAsStringSync()) as Json;
    change(json);
    return await problemWith(utf8.encode(jsonEncode(json)));
  }

  group('export then restore gives back the same data', () {
    /// Puts a backup of [db] into [target], which must then be the same.
    Future<void> expectSameIn(AppDatabase target) async {
      final backup = await checked(await exported());
      expect(await repositoryOf(target).restore(backup), isA<Ok<void>>());
      expect(await rawTables(target), await rawTables(db));
    }

    test('in an empty database', () async {
      await stored.fill();
      expect((await rawTables(db)).values, everyElement(isNotEmpty));
      await expectSameIn(memoryDatabase());
    });

    test('in place of another journey', () async {
      await stored.fill();
      final target = memoryDatabase();
      await StoredJourney(target).live(1);
      await expectSameIn(target);
    });

    test('of a journey that has only begun', () async {
      await stored.journey.start(firstDay: 1, on: const AppDate(2027, 1, 1));
      final target = memoryDatabase();
      await StoredJourney(target).fill();
      await expectSameIn(target);
    });

    test('with times from other time zones, and copies that cannot be '
        'read', () async {
      await stored.fill();
      for (final (day, time, copy) in [
        (4, '2027-01-04T20:15:30.123456 -03:30', ''),
        (5, '2027-01-05T02:00:00.000Z', '{"number": 5'),
      ]) {
        await db.customStatement(
          'UPDATE day_logs SET closed_at = ?, snapshot = ? WHERE day = ?',
          [time, copy, day],
        );
      }
      await db.customStatement(
        "UPDATE lit_targets SET lit_at = '2027-01-04T10:00:00.000 +14:00'",
      );
      await expectSameIn(memoryDatabase());
    });

    test('with days closed on dates that run backwards', () async {
      var now = DateTime(2027, 1, 10, 20);
      await withClock(Clock(() => now), () async {
        await stored.journey.start(firstDay: 1, on: AppDate.of(now));
        now = DateTime(2027, 1, 5, 20);
        await stored.closeDay(day: 1, hours: 1, line: '');
        await stored.beginNextDay();
        now = DateTime(2027, 1, 3, 20);
        await stored.closeDay(day: 2, hours: 1, line: '');
      });
      expect((await rawTables(db))['day_logs'], hasLength(2));
      await expectSameIn(memoryDatabase());
    });

    test('with a day closed after one that was opened again', () async {
      await stored.closeOverOpenDay();
      final logs = (await rawTables(db))['day_logs']!;
      expect([for (final log in logs) log['closed_on'] != null], [false, true]);
      await expectSameIn(memoryDatabase());
    });

    test('whatever is done at the same time', () async {
      var closedOverOpen = 0;
      for (var seed = 0; seed < 60; seed++) {
        final source = memoryDatabase();
        await StoredJourney(source).race(seed);
        final before = await rawTables(source);
        final target = memoryDatabase();
        final backup = await checked(await exported(repositoryOf(source)));
        expect(await repositoryOf(target).restore(backup), isA<Ok<void>>());
        expect(await rawTables(target), before, reason: 'seed $seed');
        final states = [
          for (final log in before['day_logs']!) log['closed_on'] != null,
        ];
        if (states.join(' ').contains('false true')) closedOverOpen++;
      }
      // Or the orders tried were not odd enough to prove anything.
      expect(closedOverOpen, greaterThan(0));
    });

    for (var seed = 0; seed < 30; seed++) {
      test('for a random journey, $seed', () async {
        await stored.live(seed);
        final target = memoryDatabase();
        if (seed.isEven) await StoredJourney(target).live(seed + 1, steps: 20);
        await expectSameIn(target);
      });
    }
  });

  group('the file', () {
    test(
      'is named by the app’s date and says what made it, and when',
      () async {
        await stored.fill();
        final file = await withClock(
          Clock.fixed(DateTime(2027, 1, 7, 3, 59)),
          exported,
        );
        expect(file.uri.pathSegments.last, 'diya-backup-2027-01-06.json');
        final json = jsonDecode(file.readAsStringSync()) as Json;
        expect(json['app'], 'diya');
        expect(json['backupVersion'], 2);
        expect(json['madeAt'], '2027-01-07T03:59:00.000');
        expect(json['tables'], await rawTables(db));
      },
    );

    test('holds every table and column of the database', () async {
      await stored.fill();
      final json = jsonDecode((await exported()).readAsStringSync()) as Json;
      final tables = json['tables'] as Json;
      expect(tables.keys, {for (final t in db.allTables) t.actualTableName});
      for (final table in db.allTables) {
        final rows = tables[table.actualTableName] as List<dynamic>;
        expect((rows.first as Json).keys, table.columnsByName.keys);
      }
    });

    test('tells what is in it', () async {
      await stored.fill();
      final file = await withClock(
        Clock.fixed(DateTime(2027, 1, 7, 3, 59)),
        exported,
      );
      final Backup(:madeOn, :daysClosed, :hours) = await checked(file);
      // Day 6 is open again, so it is not counted.
      expect((madeOn, daysClosed, hours), (const AppDate(2027, 1, 6), 2, 17));
    });

    test('replaces the ones made before, and nothing else', () async {
      await stored.fill();
      final other = File('${folder.path}/other.json')..writeAsStringSync('{}');
      final first = await withClock(
        Clock.fixed(DateTime(2027, 1, 6, 10)),
        exported,
      );
      final second = await withClock(
        Clock.fixed(DateTime(2027, 1, 7, 10)),
        exported,
      );
      expect(first.existsSync(), isFalse);
      expect(second.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
    });

    test('is not made before the journey begins', () async {
      expect(
        await backups.export(),
        const Err<File>('There is nothing to back up yet.'),
      );
      expect(folder.listSync(), isEmpty);
    });

    test('is one moment, even while something is being saved', () async {
      await stored.fill();
      final saves = [
        for (var i = 0; i < 20; i++)
          stored.goals.add('More $i', .daily, const AppDate(2027, 1, 7)),
      ];
      final file = await exported();
      await Future.wait(saves);
      expect(await problemWith(file.readAsBytesSync()), isNull);
    });

    test('is read from the tables in one transaction', () async {
      await stored.fill();
      final reads = _TransactionWatch();
      final watched = AppDatabase(db.executor.interceptWith(reads));
      await exported(repositoryOf(watched));
      expect(reads.outside, isEmpty);
      expect(reads.transactions, 1);
    });

    test('leaves nothing behind when the disk is full', () async {
      await stored.fill();
      final result = await IOOverrides.runZoned(
        backups.export,
        createFile: _FullDiskFile.new,
      );
      expect(
        result,
        const Err<File>(
          'The backup could not be made. Free some space on the phone, and try '
          'again.',
        ),
      );
      expect(folder.listSync(recursive: true).whereType<File>(), isEmpty);
    });

    test('is not made when the database cannot be read', () async {
      await stored.fill();
      await db.close();
      expect(await backups.export(), isA<Err<File>>());
      expect(folder.listSync(recursive: true).whereType<File>(), isEmpty);
    });

    test('is not made when it would be too large to restore', () async {
      await stored.fill();
      await stored.journey.saveNote(9, 'x' * (10 * 1024 * 1024));
      expect(
        await backups.export(),
        const Err<File>(
          'Your notes are too long for one backup. Shorten them, and try '
          'again.',
        ),
      );
    });
  });

  group('refuses', () {
    setUp(() => stored.fill());

    Json row(Json json, String table, [int index = 0]) =>
        ((json['tables'] as Json)[table] as List<dynamic>)[index] as Json;
    List<dynamic> rows(Json json, String table) =>
        (json['tables'] as Json)[table] as List<dynamic>;

    test('nothing about a good backup', () async {
      expect(await problemAfter((_) {}), isNull);
    });

    for (final (name, text) in [
      ('an empty file', ''),
      ('text', 'Dear diary'),
      ('a list', '[]'),
      ('null', 'null'),
      ('an object that says nothing', '{}'),
      ('the plan file', File('assets/plan/plan.json').readAsStringSync()),
      ('a backup of another app', '{"app":"lamp","backupVersion":1}'),
      ('another app with a newer version', '{"app":"lamp","backupVersion":9}'),
    ]) {
      test('$name as something else', () async {
        expect(await problemWith(utf8.encode(text)), _foreign);
      });
    }

    test('a picture as something else', () async {
      expect(
        await problemWith([0x89, 0x50, 0x4E, 0x47, 0xFF, 0xFE, 0, 0]),
        _foreign,
      );
    });

    test('a newer version before looking at the rest', () async {
      for (final version in [3, 99, 1e300]) {
        expect(
          await problemWith(
            utf8.encode('{"app":"diya","backupVersion":$version,"tables":7}'),
          ),
          _newer,
        );
      }
    });

    for (final version in [null, 0, -1, '1', 1.5, true]) {
      test('the version $version', () async {
        expect(
          await problemAfter((json) => json['backupVersion'] = version),
          _damaged,
        );
      });
    }

    test('a file that is cut off anywhere', () async {
      final bytes = (await exported()).readAsBytesSync();
      for (var end = 0; end < bytes.length; end += 211) {
        expect(
          await problemWith(bytes.sublist(0, end)),
          end < 13 ? _foreign : _damaged,
          reason: '$end',
        );
      }
      expect(await problemWith(bytes.sublist(0, bytes.length - 1)), _damaged);
    });

    test('text that is not UTF-8', () async {
      final bytes = (await exported()).readAsBytesSync();
      final at = utf8.decode(bytes).indexOf('Again');
      expect(at, greaterThan(0));
      final broken = Uint8List.fromList(bytes);
      broken[broken.length ~/ 2] = 0xFF;
      expect(await problemWith(broken), _damaged);
    });

    test('nothing about a byte order mark', () async {
      final bytes = (await exported()).readAsBytesSync();
      expect(await problemWith([0xEF, 0xBB, 0xBF, ...bytes]), isNull);
    });

    const largest = 10 * 1024 * 1024;

    test('more than 10 MB', () async {
      final bytes = (await exported()).readAsBytesSync();
      List<int> padded(int size) => Uint8List(size)
        ..fillRange(0, size, 0x20)
        ..setAll(0, bytes);
      expect(await problemWith(padded(largest)), isNull);
      expect(await problemWith(padded(largest + 1)), _foreign);
    });

    test('more than 10 MB without reading it', () async {
      expect(await backups.check(_HugeFile(largest + 1)), isA<Err<Backup>>());
    });

    test('a file that is not there', () async {
      expect(
        await backups.check(File('${folder.path}/gone.json')),
        const Err<Backup>('That file could not be opened. Choose it again.'),
      );
    });

    // Each of these breaks one rule.
    final changes = <String, void Function(Json json)>{
      for (final time in [null, 7, '', '2027-01-07', '2027-02-30T10:00:00.000'])
        'made at $time': (json) => json['madeAt'] = time,
      'no tables': (json) => json.remove('tables'),
      'tables in a list': (json) => json['tables'] = <Object>[],
      'an unknown table': (json) =>
          (json['tables'] as Json)['moods'] = <Object>[],
      for (final table in [
        'journey',
        'day_logs',
        'begun_days',
        'lit_targets',
        'read_items',
        'notes',
        'goals',
        'goal_ticks',
        'sittings',
      ]) ...{
        'no $table': (json) => (json['tables'] as Json).remove(table),
        '$table as an object': (json) =>
            (json['tables'] as Json)[table] = <String, Object>{},
        '$table with a row that is a list': (json) =>
            rows(json, table).add(<Object>[]),
        '$table with an extra field': (json) => row(json, table)['mood'] = 1,
        '$table with a field missing': (json) =>
            row(json, table).remove(row(json, table).keys.last),
        '$table with a row twice': (json) =>
            rows(json, table).add(row(json, table)),
      },

      'a field under another name': (json) {
        final goal = row(json, 'goals', 1)..remove('removed_on');
        goal['removedOn'] = null;
      },

      'no journey row': (json) => rows(json, 'journey').clear(),
      'a second journey': (json) =>
          rows(json, 'journey').add({...row(json, 'journey'), 'id': 2}),
      'a journey numbered 2': (json) => row(json, 'journey')['id'] = 2,

      for (final day in [0, 24, -1, 1 << 62, 4.0, '4', null, true]) ...{
        'first day $day ${day.runtimeType}': (json) =>
            row(json, 'journey')['first_day'] = day,
        for (final table in [
          'day_logs',
          'begun_days',
          'lit_targets',
          'read_items',
          'notes',
          'sittings',
        ])
          '$table on day $day ${day.runtimeType}': (json) =>
              row(json, table)['day'] = day,
      },

      for (final (table, column) in [
        ('journey', 'started_on'),
        ('day_logs', 'closed_on'),
        ('goals', 'created_on'),
        ('goals', 'removed_on'),
        ('goal_ticks', 'on_date'),
      ])
        for (final date in [
          '',
          'soon',
          '2027-02-30',
          '2027-13-01',
          '2027-1-5',
          '12027-01-05',
          '2027-01-05T10:00:00',
          20270105,
        ])
          '$column $date': (json) => row(json, table)[column] = date,
      for (final (table, column) in [
        ('journey', 'started_on'),
        ('goals', 'created_on'),
        ('goal_ticks', 'on_date'),
        ('lit_targets', 'lit_at'),
        ('read_items', 'read_at'),
        ('lit_targets', 'target_id'),
        ('read_items', 'item_id'),
        ('notes', 'text'),
        ('goals', 'text'),
        ('goals', 'repeat'),
        ('goals', 'id'),
        ('day_logs', 'hours'),
        ('day_logs', 'line'),
        ('sittings', 'id'),
        ('sittings', 'target_id'),
        ('sittings', 'began_at'),
        ('sittings', 'minutes'),
        ('sittings', 'seconds_before'),
      ])
        '$table without $column': (json) => row(json, table)[column] = null,

      for (final (table, column) in [
        ('day_logs', 'closed_at'),
        ('lit_targets', 'lit_at'),
        ('read_items', 'read_at'),
        ('sittings', 'began_at'),
        ('sittings', 'stopped_at'),
      ])
        for (final time in [
          '',
          'soon',
          '10:00',
          '2027-01-05',
          '2027-01-05T10:00:00.000',
          '2027-02-30T10:00:00.000Z',
          '2027-01-05T24:00:00.000Z',
          '2027-01-05T10:60:00.000Z',
          '2027-01-05T10:00:00.000 +15:00',
          '2027-01-05T10:00:00.000 +05:60',
          1767600000,
        ])
          '$column $time': (json) => row(json, table)[column] = time,

      for (final hours in [-1, 17, 8.5, '8'])
        '$hours hours ${hours.runtimeType}': (json) =>
            row(json, 'day_logs')['hours'] = hours,
      'a line of 121': (json) => row(json, 'day_logs')['line'] = 'न' * 121,
      'a line that is a number': (json) => row(json, 'day_logs')['line'] = 7,
      'a copy that is an object': (json) =>
          row(json, 'day_logs')['snapshot'] = <String, Object>{},
      'a note that is a number': (json) => row(json, 'notes')['text'] = 7,

      // What closes a day comes and goes together.
      for (final column in ['closed_at', 'closed_on', 'snapshot']) ...{
        'a closed day without $column': (json) =>
            row(json, 'day_logs')[column] = null,
        'an open day with $column': (json) =>
            row(json, 'day_logs', 2)[column] = row(json, 'day_logs')[column],
      },
      'a closed day before the first': (json) =>
          rows(json, 'day_logs').add({...row(json, 'day_logs'), 'day': 3}),
      'a closed day after one that is not': (json) =>
          row(json, 'day_logs', 1)['day'] = 7,

      for (final text in ['', '  ', 'x' * 61, 7])
        'a goal "$text"': (json) => row(json, 'goals')['text'] = text,
      'a weekly goal': (json) => row(json, 'goals')['repeat'] = 'weekly',
      for (final id in [
        0,
        -1,
        1.0,
        '1',
        1000000003, // One more than two goals leave room for.
        (1 << 62) - 1 + (1 << 62),
      ])
        'goal number $id ${id.runtimeType}': (json) {
          row(json, 'goals')['id'] = id;
          row(json, 'goal_ticks')['goal_id'] = id;
        },
      'a tick for a goal that is not there': (json) =>
          row(json, 'goal_ticks')['goal_id'] = 3,

      for (final minutes in [0, 241, 45.0, '45'])
        'a sitting of $minutes ${minutes.runtimeType}': (json) =>
            row(json, 'sittings')['minutes'] = minutes,
      for (final seconds in [-1, 45 * 60, 0.0])
        'a sitting with $seconds seconds before ${seconds.runtimeType}': (
          json,
        ) => row(json, 'sittings')['seconds_before'] = seconds,
      for (final year in ['0000', '1899', '3000', '9999'])
        for (final column in ['began_at', 'stopped_at'])
          'a sitting with $column in $year': (json) =>
              row(json, 'sittings')[column] = '$year-06-01T10:00:00.000Z',
      'a sitting numbered too high': (json) =>
          row(json, 'sittings')['id'] = 1000000003,
      'a sitting numbered 0': (json) => row(json, 'sittings')['id'] = 0,
      'two sittings that have not stopped': (json) =>
          row(json, 'sittings')['stopped_at'] = null,
      'sittings from before there were any': (json) =>
          json['backupVersion'] = 1,
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      test(name, () async => expect(await problemAfter(change), _damaged));
    }

    // JSON can be read with both of these in it, but not written.
    final deep = '${'[' * 200000}${']' * 200000}';
    for (final (name, value) in [('a deep list', deep), ('1e999', '1e999')]) {
      test('$name anywhere, without throwing', () async {
        final good = (await exported()).readAsStringSync();
        final json = jsonDecode(good) as Json;
        const marker = 'put it here';
        String? messageOf(String text) =>
            switch (BackupModel.decode(utf8.encode(text))) {
              Ok() => null,
              Err(:final message) => message,
            };
        void expectDamaged(Json parent, String key) {
          final before = parent[key];
          parent[key] = marker;
          final text = jsonEncode(json).replaceFirst('"$marker"', value);
          expect(messageOf(text), _damaged, reason: key);
          parent[key] = before;
        }

        expectDamaged(json, 'backupVersion');
        expectDamaged(json, 'madeAt');
        expectDamaged(json, 'tables');
        final tables = json['tables'] as Json;
        for (final table in tables.keys.toList()) {
          expectDamaged(tables, table);
          final row = (tables[table] as List<dynamic>).first as Json;
          for (final column in row.keys.toList()) {
            expectDamaged(row, column);
          }
        }
        expect(messageOf(value), _foreign);
      });
    }

    test('nothing at the limits', () async {
      final problem = await problemAfter((json) {
        row(json, 'day_logs')
          ..['hours'] = 0
          ..['line'] = '\u{1F3AF}' * 120;
        row(json, 'day_logs', 1)['hours'] = 16;
        row(json, 'goals')['text'] = '\u{1F3AF}' * 60;
        row(json, 'notes')['day'] = 23;
        row(json, 'begun_days')['day'] = 1;
        row(json, 'sittings')
          ..['minutes'] = 240
          ..['seconds_before'] = 240 * 60 - 1;
        row(json, 'lit_targets')['lit_at'] = '2028-02-29T23:59:59.999 -14:59';
      });
      expect(problem, isNull);
    });
  });

  group('restoring', () {
    late Backup backup;
    late AppDatabase target;
    late RawTables before;

    setUp(() async {
      await stored.fill();
      backup = await checked(await exported());
      target = memoryDatabase();
      final other = StoredJourney(target);
      await other.fill();
      await other.journey.saveNote(20, 'Only here');
      before = await rawTables(target);
      expect(before.values, everyElement(isNotEmpty));
    });

    for (final event in [
      'BEFORE INSERT ON goal_ticks WHEN NEW.goal_id = 2',
      'BEFORE INSERT ON day_logs',
      'BEFORE DELETE ON journey',
      'BEFORE DELETE ON goals',
    ]) {
      test('changes nothing if the database refuses $event', () async {
        await failOn(target, event);
        expect(
          await repositoryOf(target).restore(backup),
          const Err<void>(
            'The backup could not be restored. Nothing has changed.',
          ),
        );
        expect(await rawTables(target), before);
      });
    }

    test('changes nothing if the database is closed', () async {
      await target.close();
      expect(await repositoryOf(target).restore(backup), isA<Err<void>>());
    });

    test('a sitting that was running has ended after days', () async {
      await repositoryOf(target).restore(backup);
      final last = (await StoredJourney(target).sittings.watch().first).last;
      final later = last.beganAt.add(const Duration(days: 3));
      expect(last.stoppedAt, isNull);
      expect(last.isRunningAt(later), isFalse);
      expect(last.timeAt(later), const Duration(minutes: 15));
    });

    test('one from before there were sittings has none', () async {
      final file = File('test/fixtures/backup_v1.json');
      final json = jsonDecode(file.readAsStringSync()) as Json;
      final old = await checked(file);
      expect(await repositoryOf(target).restore(old), isA<Ok<void>>());
      expect(await rawTables(target), {
        ...json['tables'] as Json,
        'sittings': isEmpty,
      });
    });

    test('uses what was checked, even if the file changes after', () async {
      final file = await exported();
      final backup = await checked(file);
      file.writeAsStringSync('{}');
      expect(await repositoryOf(target).restore(backup), isA<Ok<void>>());
      expect(await rawTables(target), await rawTables(db));
    });

    test('tells whoever is watching once, with everything in place', () async {
      final other = StoredJourney(target);
      final seen = <Object?>[];
      final changes = other.journey.watch().listen(seen.add);
      addTearDown(changes.cancel);
      await pumpEventQueue();
      seen.clear();
      await repositoryOf(target).restore(backup);
      await pumpEventQueue();
      expect(seen, [await stored.journey.watch().first]);
    });

    test('leaves room for new goals', () async {
      await repositoryOf(target).restore(backup);
      final goals = StoredJourney(target).goals;
      await goals.add('New', .daily, const AppDate(2027, 1, 7));
      expect((await goals.watch().first).last.text, 'New');
    });

    Future<void> add(AppDatabase db) =>
        StoredJourney(db).goals.add('New', .daily, const AppDate(2027, 1, 7));

    Future<int> lastGoal(AppDatabase db) async =>
        (await rawTables(db))['goals']!.last['id']! as int;

    test('numbers new goals after the restored ones, whatever was there '
        'before', () async {
      for (var i = 0; i < 20; i++) {
        await add(target);
      }
      expect(await repositoryOf(target).restore(backup), isA<Ok<void>>());
      await add(target);
      expect(await lastGoal(target), 3);
    });

    test('begins at one if the backup has no goals', () async {
      final source = memoryDatabase();
      final other = StoredJourney(source);
      await other.journey.start(firstDay: 1, on: const AppDate(2027, 1, 1));
      final backup = await checked(await exported(repositoryOf(source)));
      expect(await repositoryOf(target).restore(backup), isA<Ok<void>>());
      await add(target);
      expect(await lastGoal(target), 1);
    });

    test('keeps the numbers going if it fails', () async {
      for (var i = 0; i < 20; i++) {
        await add(target);
      }
      final last = await lastGoal(target);
      await failOn(target, 'BEFORE INSERT ON goal_ticks');
      expect(await repositoryOf(target).restore(backup), isA<Err<void>>());
      // The highest number is remembered even where its goal is gone.
      await target.customStatement('DELETE FROM goals WHERE id = ?', [last]);
      await add(target);
      expect(await lastGoal(target), last + 1);
    });

    test('of the highest number allowed leaves room for goals, and for another '
        'backup', () async {
      const highest = 1000000002;
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement('UPDATE goals SET id = $highest WHERE id = 2');
      await db.customStatement(
        'UPDATE goal_ticks SET goal_id = $highest WHERE goal_id = 2',
      );
      final backup = await checked(await exported());
      final repository = repositoryOf(target);
      expect(await repository.restore(backup), isA<Ok<void>>());
      for (var i = 1; i <= 3; i++) {
        await add(target);
        expect(await lastGoal(target), highest + i);
        await checked(await exported(repository));
      }
    });
  });
}

/// Counts what is read outside a transaction.
class _TransactionWatch extends QueryInterceptor {
  int transactions = 0;
  final List<String> outside = [];

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    transactions++;
    return super.beginTransaction(parent);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (executor is! TransactionExecutor) outside.add(statement);
    return super.runSelect(executor, statement, args);
  }
}

/// Writes half of what it is given, and then finds no more room.
class _FullDiskFile extends Fake implements File {
  new(this.path);

  @override
  final String path;

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    Zone.root.run(() => File(path).writeAsBytesSync(bytes.sublist(0, 100)));
    throw const FileSystemException('No space left on device');
  }
}

/// A file that fails the test if anything reads it.
class _HugeFile extends Fake implements File {
  new(this.size);

  final int size;

  @override
  Future<int> length() async => size;
}
