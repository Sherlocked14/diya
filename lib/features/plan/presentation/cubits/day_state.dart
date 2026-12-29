import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:equatable/equatable.dart';

sealed class DayState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan or the progress has not arrived yet.
final class DayLoading extends DayState {
  const new();
}

/// The progress could not be read, and nothing has been shown yet.
final class DayFailed extends DayState {
  const new();
}

final class DayReady extends DayState {
  const new({
    required this.day,
    required this.read,
    required this.note,
    required this.isClosed,
    this.canReopen = false,
    this.isReopening = false,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// A closed day as it was, or as the plan has it if that cannot be read. Any
  /// other day as the current plan has it.
  final PlanDay day;

  /// IDs of the items in the reading list that are saved as ticked.
  final Set<String> read;

  /// The saved note, which may be behind what is being typed.
  final String note;

  /// Whether the day is read-only, apart from its note.
  final bool isClosed;

  /// Whether the day can be opened again.
  final bool canReopen;

  /// Stays true once the day is reopened, until its page has gone.
  final bool isReopening;

  /// Whether the last attempt to save a tick or the note, or to reopen the day,
  /// failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [
    day,
    read,
    note,
    isClosed,
    canReopen,
    isReopening,
    hasFailed,
    failures,
  ];
}
