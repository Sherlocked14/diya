// Drift only reads these getters while generating code, and a check has to
// name its own column.
// ignore_for_file: recursive_getters

import 'package:diya/core/database/app_date_converter.dart';
import 'package:drift/drift.dart';

/// When and where the journey began, in a single row.
@DataClassName('JourneyRow')
class Journey extends Table {
  IntColumn get id => integer().check(id.equals(1))();
  TextColumn get startedOn => text().map(const AppDateConverter())();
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
  DateTimeColumn get closedAt => dateTime().nullable()();
  TextColumn get closedOn => text().map(const AppDateConverter()).nullable()();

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
  DateTimeColumn get litAt => dateTime()();

  @override
  Set<Column> get primaryKey => {day, targetId};
}

@DataClassName('ReadItemRow')
class ReadItems extends Table {
  IntColumn get day => integer().check(day.isBetweenValues(1, 23))();
  TextColumn get itemId => text()();
  DateTimeColumn get readAt => dateTime()();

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
  TextColumn get createdOn => text().map(const AppDateConverter())();

  /// A removed goal keeps its row, so its ticks keep their meaning.
  TextColumn get removedOn => text().map(const AppDateConverter()).nullable()();
}

@DataClassName('GoalTickRow')
class GoalTicks extends Table {
  IntColumn get goalId => integer().references(Goals, #id)();
  TextColumn get onDate => text().map(const AppDateConverter())();

  @override
  Set<Column> get primaryKey => {goalId, onDate};
}
