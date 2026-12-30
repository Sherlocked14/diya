import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/journey/data/models/sitting_model.dart';
import 'package:drift/drift.dart';

/// Writes the end of the sitting that has none, or throws it away if it is too
/// short to count. Belongs in the transaction of whatever takes its place.
Future<void> stopSitting(AppDatabase db, DateTime now) async {
  final row = await (db.select(
    db.sittings,
  )..where((row) => row.stoppedAt.isNull())).getSingleOrNull();
  if (row == null) return;

  final sitting = row.toSitting();
  if (!sitting.countsAt(now)) {
    await db.delete(db.sittings).delete(row);
    return;
  }
  // Not simply now: it may have ended by itself long ago.
  final stoppedAt = sitting.beganAt.add(sitting.timeAt(now));
  await (db.update(db.sittings)..where((other) => other.id.equals(row.id)))
      .write(SittingsCompanion(stoppedAt: Value(stoppedAt)));
}
