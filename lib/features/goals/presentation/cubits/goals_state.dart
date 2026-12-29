import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:equatable/equatable.dart';

sealed class GoalsState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The goals have not arrived yet.
final class GoalsLoading extends GoalsState {
  const new();
}

/// The goals could not be read, and nothing has been shown yet.
final class GoalsFailed extends GoalsState {
  const new();
}

final class GoalsReady extends GoalsState {
  const new({
    required this.goals,
    required this.today,
    this.removed,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// The goals of [today], with what is saved about them.
  final List<Goal> goals;

  final AppDate today;

  /// ID of the goal just removed, for as long as that can be undone.
  final int? removed;

  /// Whether the last attempt to save anything failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [goals, today, removed, hasFailed, failures];
}
