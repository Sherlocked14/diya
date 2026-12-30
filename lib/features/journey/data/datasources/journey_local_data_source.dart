import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/data/datasources/closed_days.dart';
import 'package:diya/features/journey/data/datasources/stop_sitting.dart';
import 'package:drift/drift.dart';

/// Every stored row of the journey, read at one moment.
typedef JourneyRows = ({
  JourneyRow journey,
  List<DayLogRow> logs,
  List<BegunDayRow> begunDays,
  List<LitTargetRow> litTargets,
  List<ReadItemRow> readItems,
  List<NoteRow> notes,
});

class JourneyLocalDataSource {
  const new(this._db);

  final AppDatabase _db;

  /// Null while the journey has not begun.
  Stream<JourneyRows?> watch() => _db.watchTogether([
    _db.journey,
    _db.dayLogs,
    _db.begunDays,
    _db.litTargets,
    _db.readItems,
    _db.notes,
  ], _read);

  Future<JourneyRows?> _read() async {
    final journey = await _db.select(_db.journey).getSingleOrNull();
    if (journey == null) return null;
    return (
      journey: journey,
      logs: await _db.select(_db.dayLogs).get(),
      begunDays: await _db.select(_db.begunDays).get(),
      litTargets: await _db.select(_db.litTargets).get(),
      readItems: await _db.select(_db.readItems).get(),
      notes: await _db.select(_db.notes).get(),
    );
  }

  // DoNothing skips only a row that exists. InsertMode.insertOrIgnore would
  // also hide a value that breaks a CHECK.
  Future<void> start({required int firstDay, required AppDate on}) => _db
      .into(_db.journey)
      .insert(
        JourneyCompanion.insert(
          id: const Value(1),
          startedOn: on,
          firstDay: firstDay,
        ),
        onConflict: DoNothing(),
      );

  Future<void> setLit(int day, String targetId, {required bool lit}) {
    final now = clock.now();
    return _db.transaction(() async {
      if (await isDayClosed(_db, day)) return;
      if (lit) {
        await _db
            .into(_db.litTargets)
            .insert(
              LitTargetsCompanion.insert(
                day: day,
                targetId: targetId,
                litAt: now,
              ),
              onConflict: DoNothing(),
            );
      } else {
        await (_db.delete(_db.litTargets)..where(
              (row) => row.day.equals(day) & row.targetId.equals(targetId),
            ))
            .go();
      }
    });
  }

  Future<void> setRead(int day, Set<String> itemIds, {required bool read}) {
    final now = clock.now();
    return _db.transaction(() async {
      if (await isDayClosed(_db, day)) return;
      if (read) {
        for (final itemId in itemIds) {
          await _db
              .into(_db.readItems)
              .insert(
                ReadItemsCompanion.insert(
                  day: day,
                  itemId: itemId,
                  readAt: now,
                ),
                onConflict: DoNothing(),
              );
        }
      } else {
        await (_db.delete(
          _db.readItems,
        )..where((row) => row.day.equals(day) & row.itemId.isIn(itemIds))).go();
      }
    });
  }

  // In a transaction only to keep its place in line, as beginEarly is: a page
  // opened right after must find this text, or it could be saved over.
  Future<void> saveNote(int day, String text) => _db.transaction(
    () => _db
        .into(_db.notes)
        .insertOnConflictUpdate(
          NotesCompanion.insert(day: Value(day), body: text),
        ),
  );

  Future<void> close({
    required int day,
    required int hours,
    required String line,
    required AppDate on,
    required String snapshot,
  }) {
    final now = clock.now();
    return _db.transaction(() async {
      if (await isDayClosed(_db, day)) return;
      await stopSitting(_db, now);
      await _db
          .into(_db.dayLogs)
          .insertOnConflictUpdate(
            DayLogsCompanion.insert(
              day: Value(day),
              hours: hours,
              line: line,
              closedAt: Value(now),
              closedOn: Value(on),
              snapshot: Value(snapshot),
            ),
          );
    });
  }

  // In a transaction only to keep its place in line: a plain insert can be
  // overtaken by a later reopen, which would leave the day begun.
  Future<void> beginEarly(int day) => _db.transaction(
    () => _db
        .into(_db.begunDays)
        .insert(
          BegunDaysCompanion.insert(day: Value(day)),
          onConflict: DoNothing(),
        ),
  );

  Future<void> reopen(int day) => _db.transaction(() async {
    if (!await isDayClosed(_db, day)) return;
    await (_db.update(_db.dayLogs)..where((row) => row.day.equals(day))).write(
      const DayLogsCompanion(
        closedAt: Value(null),
        closedOn: Value(null),
        snapshot: Value(null),
      ),
    );
    await (_db.delete(
      _db.begunDays,
    )..where((row) => row.day.isBiggerThanValue(day))).go();
  });
}
