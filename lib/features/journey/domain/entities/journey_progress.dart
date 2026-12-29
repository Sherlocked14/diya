import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:equatable/equatable.dart';

/// Everything recorded since the journey began, by day number.
class JourneyProgress extends Equatable {
  const new({
    required this.startedOn,
    required this.firstDay,
    required this.logs,
    required this.begunEarly,
    required this.litTargets,
    required this.readItems,
    required this.notes,
  });

  final AppDate startedOn;

  /// Days before this one count as finished before the app.
  final int firstDay;

  /// Closed days, and days that were closed and then reopened.
  final Map<int, DayLog> logs;

  final Set<int> begunEarly;
  final Map<int, Set<String>> litTargets;
  final Map<int, Set<String>> readItems;
  final Map<int, String> notes;

  /// The date each closed day was closed.
  Map<int, AppDate> get closedOn => {
    for (final log in logs.values) log.day: ?log.closedOn,
  };

  @override
  List<Object?> get props => [
    startedOn,
    firstDay,
    logs,
    begunEarly,
    litTargets,
    readItems,
    notes,
  ];
}
