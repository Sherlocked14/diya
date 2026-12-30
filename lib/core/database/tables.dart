// Drift only reads these getters while generating code, and a check has to
// name its own column.
// ignore_for_file: recursive_getters

import 'package:diya/core/database/app_date_converter.dart';
import 'package:drift/drift.dart';

// A date or time that cannot be read back would stop the whole journey from
// loading, so the database refuses to store one. SQLite's date() moves
// 30 February to 2 March, which no longer equals the text it was given.

/// When and where the journey began, in a single row.
@DataClassName('JourneyRow')
class Journey extends Table {
  IntColumn get id => integer().check(id.equals(1))();
  TextColumn get startedOn => text()
      .check(const CustomExpression<bool>('"started_on" IS date("started_on")'))
      .map(const AppDateConverter())();
  IntColumn get firstDay => integer().check(firstDay.isBetweenValues(1, 23))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Days that have been closed, including those reopened since.
@DataClassName('DayLogRow')
class DayLogs extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  IntColumn get hours => integer().check(hours.isBetweenValues(0, 16))();
  TextColumn get line => text().check(line.length.isSmallerOrEqualValue(120))();

  /// The moment of closing. This, [closedOn] and [snapshot] are all empty
  /// while the day is reopened.
  DateTimeColumn get closedAt => dateTime()
      .check(
        const CustomExpression<bool>(
          '"closed_at" IS NULL OR (julianday("closed_at") IS NOT NULL '
          "AND \"closed_at\" LIKE '____-__-__T%')",
        ),
      )
      .nullable()();
  TextColumn get closedOn => text()
      .check(const CustomExpression<bool>('"closed_on" IS date("closed_on")'))
      .map(const AppDateConverter())
      .nullable()();

  /// The day of the plan as it was when closed, as JSON.
  TextColumn get snapshot => text().nullable()();

  @override
  Set<Column> get primaryKey => {day};
}

/// Days begun before their date came.
@DataClassName('BegunDayRow')
class BegunDays extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();

  @override
  Set<Column> get primaryKey => {day};
}

@DataClassName('LitTargetRow')
class LitTargets extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  TextColumn get targetId => text()();
  DateTimeColumn get litAt => dateTime().check(
    const CustomExpression<bool>(
      '"lit_at" IS NULL OR (julianday("lit_at") IS NOT NULL '
      "AND \"lit_at\" LIKE '____-__-__T%')",
    ),
  )();

  @override
  Set<Column> get primaryKey => {day, targetId};
}

@DataClassName('ReadItemRow')
class ReadItems extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  TextColumn get itemId => text()();
  DateTimeColumn get readAt => dateTime().check(
    const CustomExpression<bool>(
      '"read_at" IS NULL OR (julianday("read_at") IS NOT NULL '
      "AND \"read_at\" LIKE '____-__-__T%')",
    ),
  )();

  @override
  Set<Column> get primaryKey => {day, itemId};
}

@DataClassName('NoteRow')
class Notes extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  TextColumn get body => text().named('text')();

  @override
  Set<Column> get primaryKey => {day};
}

@DataClassName('GoalRow')
class Goals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get body => text()
      .named('text')
      .check(
        body.length.isSmallerOrEqualValue(60) & body.trim().equals('').not(),
      )();
  TextColumn get repeat => text().check(repeat.isIn(['daily', 'once']))();
  TextColumn get createdOn => text()
      .check(const CustomExpression<bool>('"created_on" IS date("created_on")'))
      .map(const AppDateConverter())();

  /// A removed goal keeps its row, so its ticks keep their meaning.
  TextColumn get removedOn => text()
      .check(const CustomExpression<bool>('"removed_on" IS date("removed_on")'))
      .map(const AppDateConverter())
      .nullable()();
}

@DataClassName('GoalTickRow')
class GoalTicks extends Table {
  IntColumn get goalId => integer().references(Goals, #id)();
  TextColumn get onDate => text()
      .check(const CustomExpression<bool>('"on_date" IS date("on_date")'))
      .map(const AppDateConverter())();

  @override
  Set<Column> get primaryKey => {goalId, onDate};
}

/// Stretches of work on a lamp. How long each one is follows from its row.
@DataClassName('SittingRow')
// Only one sitting can be without an end, so two can never run at once.
@TableIndex.sql(
  'CREATE UNIQUE INDEX one_unstopped_sitting ON sittings '
  '(stopped_at IS NULL) WHERE stopped_at IS NULL',
)
class Sittings extends Table {
  IntColumn get id => integer()();
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  TextColumn get targetId => text()();
  DateTimeColumn get beganAt => dateTime().check(
    const CustomExpression<bool>(
      '"began_at" IS NULL OR (julianday("began_at") IS NOT NULL '
      "AND \"began_at\" LIKE '____-__-__T%')",
    ),
  )();

  /// The length that was set.
  IntColumn get minutes => integer().check(minutes.isBetweenValues(1, 240))();

  /// What was already done when it went on after a pause.
  IntColumn get secondsBefore => integer().check(
    const CustomExpression<bool>(
      '"seconds_before" >= 0 AND "seconds_before" < "minutes" * 60',
    ),
  )();

  /// Empty until something stops it, even if it has ended by itself.
  DateTimeColumn get stoppedAt => dateTime()
      .check(
        const CustomExpression<bool>(
          '"stopped_at" IS NULL OR (julianday("stopped_at") IS NOT NULL '
          "AND \"stopped_at\" LIKE '____-__-__T%')",
        ),
      )
      .nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
