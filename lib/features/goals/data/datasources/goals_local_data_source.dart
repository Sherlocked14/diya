import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:drift/drift.dart';

/// The goals that were not removed and every tick, read at one moment.
typedef GoalRows = ({List<GoalRow> goals, List<GoalTickRow> ticks});

class GoalsLocalDataSource {
  const new(this._db);

  final AppDatabase _db;

  Stream<GoalRows> watch() =>
      _db.watchTogether([_db.goals, _db.goalTicks], _read);

  Future<GoalRows> _read() async => (
    goals:
        await (_db.select(_db.goals)
              ..where((row) => row.removedOn.isNull())
              ..orderBy([(row) => OrderingTerm.asc(row.id)]))
            .get(),
    ticks: await _db.select(_db.goalTicks).get(),
  );

  Future<void> add({
    required String text,
    required String repeat,
    required AppDate on,
  }) => _db
      .into(_db.goals)
      .insert(GoalsCompanion.insert(body: text, repeat: repeat, createdOn: on));

  Future<void> tick(int id, AppDate on) => _db
      .into(_db.goalTicks)
      .insert(
        GoalTicksCompanion.insert(goalId: id, onDate: on),
        onConflict: DoNothing(),
      );

  Future<void> untick(int id, AppDate on) => (_db.delete(
    _db.goalTicks,
  )..where((row) => row.goalId.equals(id) & row.onDate.equalsValue(on))).go();

  Future<void> remove(int id, AppDate on) =>
      (_db.update(_db.goals)
            ..where((row) => row.id.equals(id) & row.removedOn.isNull()))
          .write(GoalsCompanion(removedOn: Value(on)));
}
