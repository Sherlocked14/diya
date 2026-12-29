import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row_kind.dart';
import 'package:equatable/equatable.dart';

/// One day in the list of the whole plan.
class PlanRow extends Equatable {
  const new({
    required this.number,
    required this.title,
    required this.isMilestone,
    required this.kind,
    this.expected,
    this.unlit = const [],
  });

  final int number;
  final String title;
  final bool isMilestone;
  final PlanRowKind kind;

  /// When an upcoming day should open, if every day before it takes one.
  final AppDate? expected;

  /// What was left unlit when the day was closed. Empty too when nobody knows.
  final List<String> unlit;

  @override
  List<Object?> get props => [
    number,
    title,
    isMilestone,
    kind,
    expected,
    unlit,
  ];
}
