import 'package:equatable/equatable.dart';

sealed class CloseDayState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan or the progress has not arrived yet.
final class CloseDayLoading extends CloseDayState {
  const new();
}

/// The progress could not be read, and nothing has been shown yet.
final class CloseDayFailed extends CloseDayState {
  const new();
}

final class CloseDayReady extends CloseDayState {
  const new({
    required this.title,
    required this.unlit,
    required this.minutesSat,
    required this.hours,
    required this.line,
    this.isSaving = false,
    this.hasFailed = false,
    this.failures = 0,
  });

  final String title;

  /// How many lamps are not lit.
  final int unlit;

  /// The time kept on this day when the page was opened. 0 if there is none.
  final int minutesSat;

  final int hours;
  final String line;
  final bool isSaving;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [
    title,
    unlit,
    minutesSat,
    hours,
    line,
    isSaving,
    hasFailed,
    failures,
  ];
}

/// The day is not open any more, so there is nothing left to do here.
final class CloseDayOver extends CloseDayState {
  const new();
}
