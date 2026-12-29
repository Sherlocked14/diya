import 'package:diya/core/time/app_date.dart';

/// Every stored row by table, with each value as the database holds it.
typedef BackupTables = Map<String, List<Map<String, Object?>>>;

/// The content of a backup file that has been checked and can be restored.
class Backup {
  const new({
    required this.madeOn,
    required this.daysClosed,
    required this.hours,
    required this.tables,
  });

  final AppDate madeOn;

  /// Days closed in the app, leaving out those opened again since.
  final int daysClosed;

  /// The hours of those days together.
  final int hours;

  final BackupTables tables;
}
