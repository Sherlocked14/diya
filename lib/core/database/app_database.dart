import 'dart:async';

import 'package:diya/core/database/app_date_converter.dart';
import 'package:diya/core/database/tables.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// Everything the owner has recorded, kept on the phone.
@DriftDatabase(
  tables: [
    Journey,
    DayLogs,
    BegunDays,
    LitTargets,
    ReadItems,
    Notes,
    Goals,
    GoalTicks,
  ],
)
class AppDatabase extends _$AppDatabase {
  new(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // SQLite ignores foreign keys unless each connection asks for them.
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  /// The result of [read] now, and again after any of [tables] changes.
  ///
  /// Each [read] runs in one transaction, so it never sees part of a change.
  Stream<T> watchTogether<T>(
    List<TableInfo<Table, Object?>> tables,
    Future<T> Function() read,
  ) => Stream.multi((listener) {
    var isStale = false;
    var isReading = false;

    Future<void> refresh() async {
      isStale = true;
      if (isReading) return;
      isReading = true;
      while (isStale && listener.hasListener) {
        isStale = false;
        try {
          final value = await transaction(read);
          if (!listener.isClosed) listener.add(value);
        } on Object catch (error, stackTrace) {
          if (!listener.isClosed) listener.addError(error, stackTrace);
        }
      }
      isReading = false;
    }

    // Listening comes before the first read, so no change falls in between.
    final changes = tableUpdates(TableUpdateQuery.onAllTables(tables))
        .listen((_) => unawaited(refresh()), onDone: listener.close);
    listener.onCancel = changes.cancel;
    unawaited(refresh());
  });
}
