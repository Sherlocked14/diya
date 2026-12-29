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
    required this.hours,
    required this.line,
    this.isSaving = false,
    this.hasFailed = false,
  });

  final String title;

  /// How many lamps are not lit.
  final int unlit;

  final int hours;
  final String line;
  final bool isSaving;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  @override
  List<Object?> get props => [title, unlit, hours, line, isSaving, hasFailed];
}

/// The day is not open any more, so there is nothing left to do here.
final class CloseDayOver extends CloseDayState {
  const new();
}
