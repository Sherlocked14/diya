import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/journey/data/datasources/closed_days.dart';
import 'package:diya/features/journey/data/datasources/stop_sitting.dart';
import 'package:diya/features/journey/data/models/sitting_model.dart';
import 'package:drift/drift.dart';

class SittingLocalDataSource {
  const new(this._db);

  final AppDatabase _db;

  /// Every row, in the order the sittings were begun.
  Stream<List<SittingRow>> watch() => _db.watchTogether(
    [_db.sittings],
    (_db.select(
      _db.sittings,
    )..orderBy([(row) => OrderingTerm.asc(row.id)])).get,
  );

  Future<void> begin({
    required int day,
    required String targetId,
    required int minutes,
  }) {
    final now = clock.now();
    return _db.transaction(() async {
      if (await isDayClosed(_db, day)) return;
      await _replaceRunning(
        now,
        day: day,
        targetId: targetId,
        minutes: minutes,
        secondsBefore: 0,
      );
    });
  }

  Future<void> goOn({required int day, required String targetId}) {
    final now = clock.now();
    return _db.transaction(() async {
      if (await isDayClosed(_db, day)) return;
      final row = await _lastOf(day, targetId);
      final last = row?.toSitting();
      if (last == null || last.isRunningAt(now) || last.isDoneAt(now)) return;
      await _replaceRunning(
        now,
        day: day,
        targetId: targetId,
        minutes: last.length.inMinutes,
        secondsBefore: last.progressAt(now).inSeconds,
      );
    });
  }

  Future<void> pause() {
    final now = clock.now();
    return _db.transaction(() => stopSitting(_db, now));
  }

  Future<void> _replaceRunning(
    DateTime now, {
    required int day,
    required String targetId,
    required int minutes,
    required int secondsBefore,
  }) async {
    await stopSitting(_db, now);
    await _db
        .into(_db.sittings)
        .insert(
          SittingsCompanion.insert(
            day: day,
            targetId: targetId,
            beganAt: now,
            minutes: minutes,
            secondsBefore: secondsBefore,
          ),
        );
  }

  Future<SittingRow?> _lastOf(int day, String targetId) =>
      (_db.select(_db.sittings)
            ..where(
              (row) => row.day.equals(day) & row.targetId.equals(targetId),
            )
            ..orderBy([(row) => OrderingTerm.desc(row.id)])
            ..limit(1))
          .getSingleOrNull();
}
