import 'dart:convert';

import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/record/domain/entities/backup.dart';

typedef _Row = Map<String, Object?>;
typedef _Table = ({
  Set<String> key,
  Map<String, bool Function(Object?)> fields,
});

/// Every table with its primary key and what each field may hold, which is
/// never more than the database allows. A goal comes before its ticks, as the
/// database needs it to.
const Map<String, _Table> _tables = {
  'journey': (
    key: {'id'},
    fields: {'id': _isOne, 'started_on': _isDate, 'first_day': _isDay},
  ),
  'day_logs': (
    key: {'day'},
    fields: {
      'day': _isDay,
      'hours': _isHours,
      'line': _isLine,
      'closed_at': _isMomentOrNull,
      'closed_on': _isDateOrNull,
      // Not looked into: a copy that cannot be read is kept as it is.
      'snapshot': _isTextOrNull,
    },
  ),
  'begun_days': (key: {'day'}, fields: {'day': _isDay}),
  'lit_targets': (
    key: {'day', 'target_id'},
    fields: {'day': _isDay, 'target_id': _isText, 'lit_at': _isMoment},
  ),
  'read_items': (
    key: {'day', 'item_id'},
    fields: {'day': _isDay, 'item_id': _isText, 'read_at': _isMoment},
  ),
  'notes': (key: {'day'}, fields: {'day': _isDay, 'text': _isText}),
  'goals': (
    key: {'id'},
    fields: {
      'id': _isNumber,
      'text': _isGoalText,
      'repeat': _isRepeat,
      'created_on': _isDate,
      'removed_on': _isDateOrNull,
    },
  ),
  'goal_ticks': (
    key: {'goal_id', 'on_date'},
    fields: {'goal_id': _isNumber, 'on_date': _isDate},
  ),
  'sittings': (
    key: {'id'},
    fields: {
      'id': _isNumber,
      'day': _isDay,
      'target_id': _isText,
      'began_at': _isSittingMoment,
      'minutes': _isLength,
      'seconds_before': _isInt,
      'stopped_at': _isSittingMomentOrNull,
    },
  ),
};

/// The names of the tables, in an order they can be filled in.
Iterable<String> get tableNames => _tables.keys;

/// The tables in [json], or null if the database would refuse them, if they are
/// not exactly what the app writes, or if the days could not have happened.
BackupTables? soundTables(Object? json) {
  if (json is! Map<String, dynamic> || json.length != _tables.length) {
    return null;
  }
  final tables = <String, List<_Row>>{};
  for (final MapEntry(key: name, value: table) in _tables.entries) {
    final rows = json[name];
    if (rows is! List<dynamic>) return null;
    final typed = rows.whereType<_Row>().toList();
    if (typed.length != rows.length || !_areRowsOf(table, typed)) return null;
    tables[name] = typed;
  }
  return _couldHaveHappened(tables) ? tables : null;
}

bool _areRowsOf(_Table table, List<_Row> rows) {
  final areSound = rows.every(
    (row) =>
        row.length == table.fields.length &&
        table.fields.entries.every(
          (field) => row.containsKey(field.key) && field.value(row[field.key]),
        ),
  );
  if (!areSound) return false;
  // Only now is every key a number or a text, which can always be written.
  final keys = {
    for (final row in rows) jsonEncode([for (final key in table.key) row[key]]),
  };
  return keys.length == rows.length;
}

/// Asks only for what stays true whatever the owner does, also when two things
/// are saved at the same time. An earlier day can then be open while a later
/// one is closed. Dates are not compared, because the phone's clock can be set
/// back.
bool _couldHaveHappened(BackupTables tables) {
  final journey = tables['journey']!;
  if (journey.length != 1) return false;

  // A day is first closed after all before it, and its row then stays.
  var day = journey.single['first_day']! as int;
  final logs = [...tables['day_logs']!]
    ..sort((a, b) => (a['day']! as int).compareTo(b['day']! as int));
  for (final log in logs) {
    final isClosed = log['closed_on'] != null;
    if (log['day'] != day++) return false;
    if ((log['closed_at'] != null) != isClosed) return false;
    if ((log['snapshot'] != null) != isClosed) return false;
  }

  final sittings = tables['sittings']!;
  if (!_areNumberedSoundly(sittings)) return false;
  if (sittings.where((row) => row['stopped_at'] == null).length > 1) {
    return false;
  }
  for (final sitting in sittings) {
    final before = sitting['seconds_before']! as int;
    final length = (sitting['minutes']! as int) * Duration.secondsPerMinute;
    if (before < 0 || before >= length) return false;
  }

  if (!_areNumberedSoundly(tables['goals']!)) return false;
  final goals = {for (final goal in tables['goals']!) goal['id']};
  return tables['goal_ticks']!.every((tick) => goals.contains(tick['goal_id']));
}

/// Each row added raises the highest number and this limit by one, so a backup
/// made after that is good too.
bool _areNumberedSoundly(List<_Row> rows) =>
    rows.every((row) => (row['id']! as int) <= _room + rows.length);

bool _isOne(Object? value) => value is int && value == 1;

bool _isDay(Object? value) => value is int && value >= 1 && value <= 23;

bool _isHours(Object? value) =>
    value is int && value >= 0 && value <= CloseDay.maxHours;

/// The database numbers goals and sittings itself, counting on from the
/// highest. It has a limit far above this, which a file could otherwise be made
/// to reach.
const _room = 1000000000;

bool _isNumber(Object? value) => value is int && value >= 1;

bool _isInt(Object? value) => value is int;

bool _isLength(Object? value) =>
    value is int &&
    value >= Sitting.minLength.inMinutes &&
    value <= Sitting.maxLength.inMinutes;

bool _isText(Object? value) => value is String;

bool _isTextOrNull(Object? value) => value == null || _isText(value);

bool _isLine(Object? value) =>
    value is String && value.runes.length <= CloseDay.maxLine;

bool _isGoalText(Object? value) =>
    value is String &&
    value.trim().isNotEmpty &&
    value.runes.length <= Goal.maxText;

bool _isRepeat(Object? value) =>
    GoalRepeat.values.any((repeat) => repeat.name == value);

final _date = RegExp(r'^\d{4}-\d\d-\d\d$');
final _time = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.(\d{3}|\d{6})$');

/// What follows the time where a moment is stored. SQLite knows no zone that is
/// 15 hours or more from UTC.
final _zone = RegExp(r'(Z| [+-](0\d|1[0-4]):[0-5]\d)$');

bool _isDate(Object? value) =>
    value is String && _date.hasMatch(value) && _isReal('${value}T00:00:00');

bool _isDateOrNull(Object? value) => value == null || _isDate(value);

/// Whether [value] is a time as a clock on the wall shows it, with its date.
bool isTime(Object? value) =>
    value is String && _time.hasMatch(value) && _isReal(value);

bool _isMoment(Object? value) =>
    value is String &&
    _zone.hasMatch(value) &&
    isTime(value.replaceFirst(_zone, ''));

bool _isMomentOrNull(Object? value) => value == null || _isMoment(value);

/// The end of a sitting is worked out from its beginning and stored in this
/// phone's zone. A year at either edge could end up as one SQLite cannot read.
bool _isSittingMoment(Object? value) {
  if (!_isMoment(value)) return false;
  final year = int.parse((value! as String).substring(0, 4));
  return year >= 1900 && year < 3000;
}

bool _isSittingMomentOrNull(Object? value) =>
    value == null || _isSittingMoment(value);

/// Whether there is such a time. DateTime moves 30 February to 2 March, and
/// 24:00 to the next day, instead of refusing them.
bool _isReal(String time) =>
    DateTime.parse('${time}Z').toIso8601String().startsWith(time);
