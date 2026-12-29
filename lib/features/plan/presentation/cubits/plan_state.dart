import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row.dart';
import 'package:equatable/equatable.dart';

sealed class PlanState extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// The plan or the progress has not arrived yet.
final class PlanLoading extends PlanState {
  const new();
}

/// The progress could not be read, and nothing has been shown yet.
final class PlanFailed extends PlanState {
  const new();
}

final class PlanReady extends PlanState {
  const new({required this.phases, required this.rows, required this.status});

  /// In the order of their days.
  final List<Phase> phases;

  /// Every day of the plan, in order.
  final List<PlanRow> rows;

  final JourneyStatus status;

  @override
  List<Object?> get props => [phases, rows, status];
}
