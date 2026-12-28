import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';

class JourneyRepositoryImpl implements JourneyRepository {
  const new(this._local, this._codec);

  final JourneyLocalDataSource _local;
  final PlanDayCodec _codec;

  @override
  Stream<JourneyProgress?> watch() => _local
      .watch()
      .map((rows) => rows == null ? null : _toProgress(rows))
      .distinct();

  @override
  Future<void> start({required int firstDay, required AppDate on}) =>
      _local.start(firstDay: firstDay, on: on);

  @override
  Future<void> setLit(int day, String targetId, {required bool lit}) =>
      _local.setLit(day, targetId, lit: lit);

  @override
  Future<void> setRead(int day, Set<String> itemIds, {required bool read}) =>
      _local.setRead(day, itemIds, read: read);

  @override
  Future<void> saveNote(int day, String text) => _local.saveNote(day, text);

  @override
  Future<void> close({
    required PlanDay day,
    required int hours,
    required String line,
    required AppDate on,
  }) => _local.close(
    day: day.number,
    hours: hours,
    line: line,
    on: on,
    snapshot: _codec.encode(day),
  );

  @override
  Future<void> beginEarly(int day) => _local.beginEarly(day);

  @override
  Future<void> reopen(int day) => _local.reopen(day);

  JourneyProgress _toProgress(JourneyRows rows) {
    final litTargets = <int, Set<String>>{};
    for (final row in rows.litTargets) {
      (litTargets[row.day] ??= {}).add(row.targetId);
    }
    final readItems = <int, Set<String>>{};
    for (final row in rows.readItems) {
      (readItems[row.day] ??= {}).add(row.itemId);
    }
    return JourneyProgress(
      startedOn: rows.journey.startedOn,
      firstDay: rows.journey.firstDay,
      logs: {
        for (final row in rows.logs)
          row.day: _toLog(
            row,
            lit: litTargets[row.day] ?? const {},
            read: readItems[row.day] ?? const {},
          ),
      },
      begunEarly: {for (final row in rows.begunDays) row.day},
      litTargets: litTargets,
      readItems: readItems,
      notes: {for (final row in rows.notes) row.day: row.body},
    );
  }

  DayLog _toLog(
    DayLogRow row, {
    required Set<String> lit,
    required Set<String> read,
  }) {
    final snapshot = _readSnapshot(row.snapshot);
    return DayLog(
      day: row.day,
      hours: row.hours,
      line: row.line,
      closedOn: row.closedOn,
      snapshot: snapshot,
      unlit: snapshot == null
          ? const {}
          : _unlitIn(snapshot, lit: lit, read: read),
    );
  }

  // One damaged copy must not keep the rest of the journey from loading.
  PlanDay? _readSnapshot(String? text) => switch (text) {
    null => null,
    final text => switch (_codec.decode(text)) {
      Ok(value: final day) => day,
      Err() => null,
    },
  };

  Set<String> _unlitIn(
    PlanDay day, {
    required Set<String> lit,
    required Set<String> read,
  }) {
    final isAllRead = day.reading.every((item) => read.contains(item.id));
    return {
      for (final target in day.targets)
        if (target.followsReading ? !isAllRead : !lit.contains(target.id))
          target.id,
    };
  }
}
