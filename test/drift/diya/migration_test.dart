import 'dart:convert';
import 'dart:io';

import 'package:diya/core/database/app_database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/backup.dart';
import '../../helpers/database.dart';
import 'generated/schema.dart';

void main() {
  final verifier = SchemaVerifier(GeneratedHelper());

  // Opening the same file again is what these tests are about.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDownAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);

  test('version 1 becomes version 2', () async {
    final db = AppDatabase(await verifier.startAt(1));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);
  });

  test('every row on the phone stays as it was', () async {
    final backup = jsonDecode(
      File('test/fixtures/backup_v1.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tables = backup['tables'] as Map<String, dynamic>;
    final schema = await verifier.schemaAt(1);
    for (final MapEntry(key: name, value: rows) in tables.entries) {
      for (final row in (rows as List<dynamic>).cast<Map<String, dynamic>>()) {
        final places = List.filled(row.length, '?').join(', ');
        schema.rawDatabase.execute(
          'INSERT INTO $name (${row.keys.join(', ')}) VALUES ($places)',
          row.values.toList(),
        );
      }
    }

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    expect(await rawTables(db), {...tables, 'sittings': isEmpty});
  });

  test('an upgrade that is cut short leaves nothing, and can be finished '
      'later', () async {
    final schema = await verifier.schemaAt(1);
    Future<void> open() async {
      final db = AppDatabase(schema.newConnection());
      try {
        await db.select(db.sittings).get();
      } finally {
        await db.close();
      }
    }

    // Stands in the way of the last thing the upgrade makes.
    schema.rawDatabase.execute('CREATE TABLE one_unstopped_sitting (x)');
    await expectLater(open(), throwsMessage('one_unstopped_sitting'));
    expect(
      schema.rawDatabase.select(
        "SELECT name FROM sqlite_master WHERE name = 'sittings'",
      ),
      isEmpty,
    );
    schema.rawDatabase.execute('DROP TABLE one_unstopped_sitting');
    await open();
  });
}
