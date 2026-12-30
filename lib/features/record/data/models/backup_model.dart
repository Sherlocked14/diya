import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/record/data/models/backup_rules.dart';
import 'package:diya/features/record/domain/entities/backup.dart';

/// The text of a backup file.
abstract final class BackupModel {
  static const _app = 'diya';
  static const _version = 2;

  static const Err<Backup> notABackup = Err(
    'That is not a Diya backup. Choose a file whose name starts with '
    'diya-backup.',
  );
  static const _damaged = Err<Backup>(
    'That backup is damaged. Choose another one.',
  );
  static const _newer = Err<Backup>(
    'That backup was made by a newer version of Diya. Update the app first.',
  );

  static List<int> encode(BackupTables tables) => utf8.encode(
    jsonEncode({
      'app': _app,
      'backupVersion': _version,
      'madeAt': clock.now().toIso8601String(),
      'tables': tables,
    }),
  );

  /// Never throws, because the file may be anything.
  static Result<Backup> decode(List<int> bytes) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      return _startsLikeOurs(bytes) ? _damaged : notABackup;
    }
    if (json is! Map<String, dynamic> || json['app'] != _app) return notABackup;

    // Before the rest, which a newer version may have changed.
    final version = json['backupVersion'];
    if (version is num && version > _version && version % 1 == 0) return _newer;
    if (version is! int || version < 1) return _damaged;

    final madeAt = json['madeAt'];
    final tables = soundTables(
      version == 1 ? _withSittings(json['tables']) : json['tables'],
    );
    if (!isTime(madeAt) || tables == null) return _damaged;
    final closed = tables['day_logs']!.where((log) => log['closed_on'] != null);
    return Ok(
      Backup(
        madeOn: AppDate.of(DateTime.parse(madeAt! as String)),
        daysClosed: closed.length,
        hours: closed.fold(0, (sum, log) => sum + (log['hours']! as int)),
        tables: tables,
      ),
    );
  }

  /// Version 1 was made before there were sittings. A file that says so and has
  /// them was not written by the app.
  static Object? _withSittings(Object? tables) =>
      tables is Map<String, dynamic> && !tables.containsKey('sittings')
      ? {...tables, 'sittings': <Object?>[]}
      : null;

  static bool _startsLikeOurs(List<int> bytes) =>
      utf8.decode(bytes, allowMalformed: true).startsWith('{"app":"$_app"');
}
