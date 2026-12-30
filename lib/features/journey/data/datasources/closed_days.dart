import 'package:diya/core/database/app_database.dart';

/// Whether [day] is closed now. A reopened day is not.
Future<bool> isDayClosed(AppDatabase db, int day) async {
  final log = await (db.select(
    db.dayLogs,
  )..where((row) => row.day.equals(day))).getSingleOrNull();
  return log?.closedOn != null;
}
