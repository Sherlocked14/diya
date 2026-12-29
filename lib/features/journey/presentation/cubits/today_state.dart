import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:equatable/equatable.dart';

sealed class TodayState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan or the progress has not arrived yet.
final class TodayLoading extends TodayState {
  const new();
}

/// The progress could not be read, and nothing has been shown yet.
final class TodayFailed extends TodayState {
  const new();
}

final class TodayOpen extends TodayState {
  const new({
    required this.day,
    required this.lit,
    required this.status,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// The open day, as the current plan has it.
  final PlanDay day;

  /// Whether each target of [day] is saved as lit.
  final List<bool> lit;

  final JourneyStatus status;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [day, lit, status, hasFailed, failures];
}

/// The day is closed and the next one has not opened.
final class TodayResting extends TodayState {
  const new({
    required this.day,
    required this.status,
    required this.nextTitle,
    this.isBeginning = false,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// The closed day as it was, or as the plan has it if that cannot be read.
  final PlanDay day;

  final JourneyStatus status;

  /// The title of the day that opens next.
  final String? nextTitle;

  /// Whether the next day is being begun.
  final bool isBeginning;

  /// Whether the last attempt to begin it failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [
    day,
    status,
    nextTitle,
    isBeginning,
    hasFailed,
    failures,
  ];
}

/// The last day is closed.
final class TodayComplete extends TodayState {
  const new({required this.day, required this.status});

  /// The last day as it was, or as the plan has it if that cannot be read.
  final PlanDay day;

  final JourneyStatus status;

  @override
  List<Object?> get props => [day, status];
}
