import 'package:diya/core/time/app_date.dart';
import 'package:equatable/equatable.dart';

/// Where the journey stands on a given date.
class JourneyStatus extends Equatable {
  const new({
    required this.position,
    required this.totalDays,
    required this.calendarDay,
    required this.drift,
    required this.isResting,
    required this.isComplete,
    required this.finishDate,
  });

  /// The plan day to show.
  final int position;

  /// How many days the plan has.
  final int totalDays;

  /// The plan day the calendar has reached.
  final int calendarDay;

  /// Days behind the calendar, negative when ahead of it.
  final int drift;

  /// The day at [position] is closed and the next one has not opened.
  final bool isResting;

  final bool isComplete;

  final AppDate finishDate;

  /// Whether [day] is the one that is open.
  bool isOpen(int day) => !isResting && !isComplete && day == position;

  @override
  List<Object?> get props => [
    position,
    totalDays,
    calendarDay,
    drift,
    isResting,
    isComplete,
    finishDate,
  ];
}
