import 'dart:async';

import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery, Value;
import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/database.dart';

/// Each of these would stop the journey from loading if it were stored.
const _badDates = ['', 'soon', '2027-02-30', '2027-13-01', '2027-1-5'];
const _badMoments = ['', 'soon', '2027-13-01T10:00:00', '10:00'];

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());

  Future<void> run(String sql) => db.customStatement(sql);

  group('allows', () {
    for (final sql in [
      _journey(firstDay: 1),
      _journey(firstDay: 23),
      _dayLog(day: 1, hours: 0, line: ''),
      _dayLog(day: 23, hours: 16, line: 'x' * 120),
      _goal('x'),
      _goal('x' * 60, repeat: 'once'),
      _sitting(minutes: 1),
      _sitting(minutes: 240, secondsBefore: 240 * 60 - 1),
    ]) {
      test(sql, () => run(sql));
    }
  });

  group('refuses', () {
    for (final sql in [
      _journey(firstDay: 0),
      _journey(firstDay: 24),
      _journey(id: 2),
      _dayLog(hours: -1),
      _dayLog(hours: 17),
      _dayLog(line: 'x' * 121),
      for (final day in [0, 24]) ...[
        _dayLog(day: day),
        'INSERT INTO begun_days (day) VALUES ($day)',
        "INSERT INTO lit_targets VALUES ($day, 'a', '2027-01-01T10:00:00')",
        "INSERT INTO read_items VALUES ($day, 'a', '2027-01-01T10:00:00')",
        "INSERT INTO notes (day, text) VALUES ($day, 'a')",
        _sitting(day: day),
      ],
      _goal(''),
      _goal('   '),
      _goal('x' * 61),
      _goal('x', repeat: 'weekly'),
      _sitting(minutes: 0),
      _sitting(minutes: 241),
      _sitting(secondsBefore: -1),
      _sitting(secondsBefore: 45 * 60),
      for (final date in _badDates) ..._insertsOfDate(date),
      for (final moment in _badMoments) ..._insertsOfMoment(moment),
    ]) {
      test(sql, () => expectLater(run(sql), throwsCheckFailure));
    }

    test('a second journey', () async {
      await run(_journey());
      await expectLater(
        run(_journey()),
        throwsMessage('UNIQUE constraint failed'),
      );
    });

    test('a second sitting that has not stopped', () async {
      await run(_sitting());
      await run(_sitting());
      await run(_sitting(stoppedAt: null));
      await expectLater(
        run(_sitting(stoppedAt: null)),
        throwsMessage('UNIQUE constraint failed'),
      );
    });

    test('a tick for a goal that does not exist', () async {
      await expectLater(
        run("INSERT INTO goal_ticks VALUES (1, '2027-01-01')"),
        throwsMessage('FOREIGN KEY constraint failed'),
      );
    });
  });

  test('dates are stored as yyyy-MM-dd text', () async {
    await db
        .into(db.journey)
        .insert(
          JourneyCompanion.insert(
            startedOn: const AppDate(2027, 1, 5),
            firstDay: 4,
          ),
        );

    final raw = await db
        .customSelect('SELECT started_on FROM journey')
        .getSingle();

    expect(raw.read<String>('started_on'), '2027-01-05');
    final row = await db.select(db.journey).getSingle();
    expect(row.startedOn, const AppDate(2027, 1, 5));
  });

  group('watchTogether', () {
    Future<int> count(String table) async {
      final row = await db
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      return row.read<int>('n');
    }

    Future<void> writeBoth(int day) => db.transaction(() async {
      await db
          .into(db.notes)
          .insert(NotesCompanion.insert(day: Value(day), body: 'a'));
      await db
          .into(db.begunDays)
          .insert(BegunDaysCompanion.insert(day: Value(day)));
    });

    test('a change during a read is neither mixed in nor missed', () async {
      final halfway = Completer<void>();
      final seen = <(int, int)>[];
      final subscription = db
          .watchTogether([db.notes, db.begunDays], () async {
            final notes = await count('notes');
            if (!halfway.isCompleted) halfway.complete();
            await pumpEventQueue();
            return (notes, await count('begun_days'));
          })
          .listen(seen.add);
      addTearDown(subscription.cancel);

      await halfway.future;
      await writeBoth(5);
      await pumpEventQueue(times: 100);

      expect(seen, [(0, 0), (1, 1)]);
    });

    test('a cancelled listener causes no more reads', () async {
      var reads = 0;
      final stream = db.watchTogether([db.notes], () async => ++reads);
      final subscription = stream.listen((_) {});
      final other = stream.listen((_) {});
      addTearDown(other.cancel);
      await pumpEventQueue();
      expect(reads, 2);

      await subscription.cancel();
      await writeBoth(5);
      await pumpEventQueue();

      expect(reads, 3);
    });

    test('a change announced during a read causes another read', () async {
      var reads = 0;
      final halfway = Completer<void>();
      final subscription = db
          .watchTogether([db.notes], () async {
            reads++;
            if (!halfway.isCompleted) halfway.complete();
            await pumpEventQueue();
          })
          .listen((_) {});
      addTearDown(subscription.cancel);

      await halfway.future;
      db.markTablesUpdated([db.notes]);
      await pumpEventQueue(times: 100);

      expect(reads, 2);
    });

    test('cancelling lets go of the database', () async {
      final updates = StreamController<Set<TableUpdate>>();
      addTearDown(updates.close);
      await db.close();
      final spy = _UpdatesFrom(updates.stream);
      addTearDown(spy.close);

      final subscription = spy
          .watchTogether([spy.notes], () async {})
          .listen((_) {});
      expect(updates.hasListener, isTrue);
      await subscription.cancel();

      expect(updates.hasListener, isFalse);
    });

    test('a failed read is reported and later changes arrive', () async {
      var isBroken = true;
      final events = <Object>[];
      final subscription = db
          .watchTogether([db.notes], () async {
            if (isBroken) throw StateError('broken');
            return await count('notes');
          })
          .listen(events.add, onError: events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      isBroken = false;
      await writeBoth(5);
      await pumpEventQueue();

      expect(events, [isA<StateError>(), 1]);
    });

    group('a failed read', () {
      late int reads;
      late bool isBroken;
      late List<Object> events;

      /// Runs [body] in faked time, once the first read has failed.
      void afterFailing(
        void Function(FakeAsync async, StreamSubscription<int> listening) body,
      ) => fakeAsync((async) {
        reads = 0;
        isBroken = true;
        events = [];
        final listening = db
            .watchTogether([db.notes], () async {
              reads++;
              if (isBroken) throw StateError('broken');
              return await count('notes');
            })
            .listen(events.add, onError: events.add);
        async.elapse(Duration.zero);
        expect(events, [isA<StateError>()]);
        body(async, listening);
        unawaited(listening.cancel());
        async.elapse(Duration.zero);
        expect(async.pendingTimers, isEmpty);
      });

      test('is tried again after one second', () {
        afterFailing((async, _) {
          isBroken = false;
          async.elapse(const Duration(milliseconds: 999));
          expect(reads, 1);
          async.elapse(const Duration(milliseconds: 1));
          expect(events, [isA<StateError>(), 0]);
          async.elapse(const Duration(minutes: 1));
          expect(reads, 2);
        });
      });

      test('is tried again only once', () {
        afterFailing((async, _) {
          async.elapse(const Duration(minutes: 1));
          expect(events, [isA<StateError>(), isA<StateError>()]);
          expect(reads, 2);
        });
      });

      test('is not tried again once a change has been read', () {
        afterFailing((async, _) {
          isBroken = false;
          db.markTablesUpdated([db.notes]);
          async.elapse(const Duration(minutes: 1));
          expect(events, [isA<StateError>(), 0]);
          expect(reads, 2);
        });
      });

      test('after a later change has a second try of its own', () {
        afterFailing((async, _) {
          async.elapse(const Duration(minutes: 1));
          db.markTablesUpdated([db.notes]);
          async.elapse(Duration.zero);
          expect(reads, 3);
          async.elapse(const Duration(minutes: 1));
          expect(reads, 4);
        });
      });

      test('leaves a change during the second try with one of its own', () {
        fakeAsync((async) {
          final tries = [for (var i = 0; i < 4; i++) Completer<void>()];
          var reads = 0;
          final listening = db
              .watchTogether([db.notes], () => tries[reads++].future)
              .listen((_) {}, onError: (_) {});
          void fail(int i) {
            tries[i].completeError(StateError('broken'));
            async.elapse(Duration.zero);
          }

          async.elapse(Duration.zero);
          fail(0);
          async.elapse(const Duration(seconds: 1));
          expect(reads, 2);
          db.markTablesUpdated([db.notes]);
          async.elapse(Duration.zero);
          fail(1);
          expect(reads, 3);
          fail(2);
          async.elapse(const Duration(seconds: 1));
          expect(reads, 4);
          fail(3);
          async.elapse(const Duration(minutes: 1));
          expect(reads, 4);
          unawaited(listening.cancel());
        });
      });

      test('is not tried again for a listener that has left', () {
        afterFailing((async, listening) {
          expect(async.pendingTimers, isNotEmpty);
          unawaited(listening.cancel());
          expect(async.pendingTimers, isEmpty);
          async.elapse(const Duration(minutes: 1));
          expect(reads, 1);
        });
      });

      test('that ends after the listener left is not tried again', () {
        fakeAsync((async) {
          final reading = Completer<void>();
          final listening = db
              .watchTogether([db.notes], () => reading.future)
              .listen((_) {});
          async.elapse(Duration.zero);
          unawaited(listening.cancel());
          reading.completeError(StateError('broken'));
          async.elapse(Duration.zero);
          expect(async.pendingTimers, isEmpty);
        });
      });

      test('is not tried again on a closed database', () {
        afterFailing((async, _) {
          unawaited(db.close());
          async.elapse(const Duration(minutes: 1));
          expect(reads, 1);
        });
      });
    });

    test('closing the database ends the stream', () async {
      final done = expectLater(
        db.watchTogether([db.notes], () => count('notes')),
        emitsInOrder([0, emitsDone]),
      );
      await pumpEventQueue();
      await db.close();
      await done;
    });
  });
}

/// A database whose changes are announced by the test.
class _UpdatesFrom extends AppDatabase {
  new(this._updates) : super(NativeDatabase.memory());

  final Stream<Set<TableUpdate>> _updates;

  @override
  Stream<Set<TableUpdate>> tableUpdates([
    TableUpdateQuery query = const TableUpdateQuery.any(),
  ]) => _updates;
}

String _journey({int id = 1, int firstDay = 4}) =>
    'INSERT INTO journey (id, started_on, first_day) '
    "VALUES ($id, '2027-01-01', $firstDay)";

String _dayLog({int day = 8, int hours = 8, String line = 'Done'}) =>
    'INSERT INTO day_logs (day, hours, line) '
    "VALUES ($day, $hours, '$line')";

String _goal(String text, {String repeat = 'daily'}) =>
    'INSERT INTO goals (text, repeat, created_on) '
    "VALUES ('$text', '$repeat', '2027-01-01')";

String _sitting({
  int day = 8,
  String beganAt = '2027-01-08T10:00:00',
  int minutes = 45,
  int secondsBefore = 0,
  String? stoppedAt = '2027-01-08T10:30:00',
}) {
  final stopped = stoppedAt == null ? 'NULL' : "'$stoppedAt'";
  return 'INSERT INTO sittings '
      '(day, target_id, began_at, minutes, seconds_before, stopped_at) '
      "VALUES ($day, 'a', '$beganAt', $minutes, $secondsBefore, $stopped)";
}

List<String> _insertsOfDate(String date) {
  const log = 'INSERT INTO day_logs (day, hours, line, closed_on)';
  const goal = 'INSERT INTO goals (text, repeat, created_on, removed_on)';
  return [
    "INSERT INTO journey VALUES (1, '$date', 4)",
    "$log VALUES (4, 8, '', '$date')",
    "$goal VALUES ('x', 'daily', '$date', NULL)",
    "$goal VALUES ('x', 'daily', '2027-01-01', '$date')",
    "INSERT INTO goal_ticks VALUES (1, '$date')",
  ];
}

List<String> _insertsOfMoment(String moment) {
  const log = 'INSERT INTO day_logs (day, hours, line, closed_at)';
  return [
    "INSERT INTO lit_targets VALUES (4, 'a', '$moment')",
    "INSERT INTO read_items VALUES (4, 'a', '$moment')",
    "$log VALUES (4, 8, '', '$moment')",
    _sitting(beganAt: moment),
    _sitting(stoppedAt: moment),
  ];
}
