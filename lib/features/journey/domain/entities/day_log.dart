import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:equatable/equatable.dart';

/// What was recorded when a day was closed.
class DayLog extends Equatable {
  const new({
    required this.day,
    required this.hours,
    required this.line,
    required this.closedOn,
    required this.snapshot,
    required this.unlit,
  });

  final int day;
  final int hours;

  /// The closing line of the diary, which may be empty.
  final String line;

  /// Null once the day has been reopened.
  final AppDate? closedOn;

  /// The day as it was when closed. Null for a reopened day, and for a closed
  /// one whose copy can no longer be read.
  final PlanDay? snapshot;

  /// IDs of the targets in [snapshot] that were left unlit.
  final Set<String> unlit;

  @override
  List<Object?> get props => [day, hours, line, closedOn, snapshot, unlit];
}
