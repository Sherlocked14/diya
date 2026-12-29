import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:equatable/equatable.dart';

sealed class StartState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan has not arrived yet.
final class StartLoading extends StartState {
  const new();
}

final class StartChoosing extends StartState {
  const new({
    required this.day,
    required this.lastDay,
    this.isSaving = false,
    this.hasFailed = false,
    this.failures = 0,
  });

  /// The day chosen so far.
  final PlanDay day;

  final int lastDay;

  /// Stays true once saved, until the app moves on.
  final bool isSaving;

  /// Whether the last attempt to save failed.
  final bool hasFailed;

  /// How many times saving has failed so far.
  final int failures;

  @override
  List<Object?> get props => [day, lastDay, isSaving, hasFailed, failures];
}
