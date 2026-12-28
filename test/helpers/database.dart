import 'package:diya/core/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// An empty database that is closed when the test ends.
AppDatabase memoryDatabase() {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// Makes the database refuse [event], such as `BEFORE DELETE ON notes`.
Future<void> failOn(AppDatabase db, String event) => db.customStatement(
  "CREATE TRIGGER broken $event BEGIN SELECT RAISE(ABORT, 'broken'); END",
);

Matcher throwsMessage(String text) => throwsA(
  predicate<Object>(
    (error) => error.toString().contains(text),
    'mentions "$text"',
  ),
);

final Matcher throwsCheckFailure = throwsMessage('CHECK constraint failed');
