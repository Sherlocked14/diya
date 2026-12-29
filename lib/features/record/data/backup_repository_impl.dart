import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/record/data/models/backup_model.dart';
import 'package:diya/features/record/data/models/backup_rules.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';

class BackupRepositoryImpl implements BackupRepository {
  const new(this._db, this._temporaryFolder);

  static const int _maxBytes = 10 * 1024 * 1024;

  final AppDatabase _db;
  final Future<Directory> Function() _temporaryFolder;

  @override
  Future<Result<File>> export() async {
    try {
      final tables = await _db.transaction(_readAll);
      if (tables['journey']!.isEmpty) {
        return const Err('There is nothing to back up yet.');
      }
      final bytes = BackupModel.encode(tables);
      if (bytes.length > _maxBytes) {
        return const Err(
          'Your notes are too long for one backup. Shorten them, and try '
          'again.',
        );
      }
      return Ok(await _write(bytes));
    } on Object {
      return const Err(
        'The backup could not be made. Free some space on the phone, and try '
        'again.',
      );
    }
  }

  @override
  Future<Result<Backup>> check(File file) async {
    try {
      if (await file.length() > _maxBytes) return BackupModel.notABackup;
      return BackupModel.decode(await file.readAsBytes());
    } on Object {
      return const Err('That file could not be opened. Choose it again.');
    }
  }

  @override
  Future<Result<void>> restore(Backup backup) async {
    try {
      await _db.transaction(() => _replaceAll(backup.tables));
      return const Ok(null);
    } on Object {
      return const Err(
        'The backup could not be restored. Nothing has changed.',
      );
    }
  }

  /// The values as SQLite holds them. Drift would turn a time into this phone's
  /// zone, and it could not be written back as it was.
  Future<BackupTables> _readAll() async => {
    for (final name in tableNames)
      name: [
        for (final row
            in await _db
                .customSelect('SELECT * FROM "$name" ORDER BY rowid')
                .get())
          row.data,
      ],
  };

  Future<void> _replaceAll(BackupTables tables) async {
    for (final name in tableNames.toList().reversed) {
      await _db.customStatement('DELETE FROM "$name"');
    }
    // Where SQLite keeps the highest number a goal ever had. It would go on
    // from there, and not from the goals of the backup.
    await _db.customStatement('DELETE FROM sqlite_sequence');
    for (final name in tableNames) {
      for (final row in tables[name]!) {
        final columns = row.keys.map((column) => '"$column"').join(', ');
        final places = List.filled(row.length, '?').join(', ');
        await _db.customStatement(
          'INSERT INTO "$name" ($columns) VALUES ($places)',
          row.values.toList(),
        );
      }
    }
    _db.markTablesUpdated(_db.allTables);
  }

  Future<File> _write(List<int> bytes) async {
    final folder = Directory('${(await _temporaryFolder()).path}/backup');
    if (folder.existsSync()) await folder.delete(recursive: true);
    final today = AppDate.of(clock.now()).iso;
    final file = File('${folder.path}/diya-backup-$today.json');
    try {
      await folder.create(recursive: true);
      return await file.writeAsBytes(bytes, flush: true);
    } on Object {
      if (folder.existsSync()) await folder.delete(recursive: true);
      rethrow;
    }
  }
}
