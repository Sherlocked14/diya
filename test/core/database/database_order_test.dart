import 'dart:async';
import 'dart:io';

import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The phone keeps the database on another isolate, where a plain insert can
  // be overtaken by a transaction that was asked for later.
  test('beginning a day and then reopening happen in that order', () async {
    final folder = Directory.systemTemp.createTempSync('diya_order');
    addTearDown(() => folder.deleteSync(recursive: true));

    for (var run = 0; run < 10; run++) {
      final db = AppDatabase(
        NativeDatabase.createInBackground(File('${folder.path}/$run.sqlite')),
      );
      final local = JourneyLocalDataSource(db);
      await local.start(firstDay: 8, on: const AppDate(2027, 1, 5));
      await local.close(
        day: 8,
        hours: 8,
        line: '',
        on: const AppDate(2027, 1, 5),
        snapshot: '{}',
      );

      unawaited(local.watch().first);
      await Future.wait([local.beginEarly(9), local.reopen(8)]);

      expect(await db.select(db.begunDays).get(), isEmpty, reason: 'run $run');
      await db.close();
    }
  });

  test('a page opened right after a note is saved finds that note', () async {
    final folder = Directory.systemTemp.createTempSync('diya_order');
    addTearDown(() => folder.deleteSync(recursive: true));

    for (var run = 0; run < 10; run++) {
      final db = AppDatabase(
        NativeDatabase.createInBackground(File('${folder.path}/$run.sqlite')),
      );
      final local = JourneyLocalDataSource(db);
      await local.start(firstDay: 8, on: const AppDate(2027, 1, 5));

      unawaited(local.setRead(8, {'a'}, read: true));
      unawaited(local.saveNote(8, 'typed'));
      final rows = await local.watch().first;

      expect(rows!.notes.single.body, 'typed', reason: 'run $run');
      await db.close();
    }
  });
}
