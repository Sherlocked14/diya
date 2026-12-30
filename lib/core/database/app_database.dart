import 'dart:async';

import 'package:diya/core/database/app_database.steps.dart';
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
    Sittings,
  ],
)
class AppDatabase extends _$AppDatabase {
  new(super.e);

  static const _pause = Duration(seconds: 1);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // All or nothing. Android may stop the app halfway, and an index that is
    // already there would keep the database from ever opening again.
    onCreate: (m) => transaction(m.createAll),
    onUpgrade: (m, from, to) => transaction(
      () => stepByStep(
        from1To2: (m, schema) async {
          await m.createTable(schema.sittings);
          await m.createIndex(schema.oneUnstoppedSitting);
        },
      )(m, from, to),
    ),
    // SQLite ignores foreign keys unless each connection asks for them.
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  /// The result of [read] now, and again after any of [tables] changes.
  ///
  /// Each [read] runs in one transaction, so it never sees part of a change.
  /// One that fails is tried again once, or the listener would stay out of date
  /// until the next change.
  Stream<T> watchTogether<T>(
    List<TableInfo<Table, Object?>> tables,
    Future<T> Function() read,
  ) => Stream.multi((listener) {
    var isStale = false;
    var isReading = false;
    Timer? again;

    Future<void> refresh({bool isRetry = false}) async {
      again?.cancel();
      isStale = true;
      if (isReading) return;
      isReading = true;
      var mayRetry = !isRetry;
      while (isStale && listener.hasListener) {
        isStale = false;
        try {
          final value = await transaction(read);
          if (!listener.isClosed) listener.add(value);
        } on Object catch (error, stackTrace) {
          if (!listener.isClosed) listener.addError(error, stackTrace);
          if (mayRetry && !isStale && listener.hasListener) {
            again = Timer(_pause, () => unawaited(refresh(isRetry: true)));
          }
        }
        // Another round means a change, which has a second try of its own.
        mayRetry = true;
      }
      isReading = false;
    }

    // Listening comes before the first read, so no change falls in between.
    final changes = tableUpdates(TableUpdateQuery.onAllTables(tables))
        .listen((_) => unawaited(refresh()), onDone: listener.close);
    listener.onCancel = () {
      again?.cancel();
      return changes.cancel();
    };
    unawaited(refresh());
  });
}
