import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:equatable/equatable.dart';

/// A personal goal beside the plan. It never holds a day open.
class Goal extends Equatable {
  const new({
    required this.id,
    required this.text,
    required this.repeat,
    required this.createdOn,
    required this.tickedOn,
  });

  /// The most code points [text] can have, which is how the database counts.
  static const maxText = 60;

  final int id;
  final String text;
  final GoalRepeat repeat;
  final AppDate createdOn;
  final Set<AppDate> tickedOn;

  /// A one-off goal leaves the day after it is ticked.
  bool isVisibleOn(AppDate today) => switch (repeat) {
    GoalRepeat.daily => true,
    GoalRepeat.once => !tickedOn.any((date) => date.isBefore(today)),
  };

  @override
  List<Object?> get props => [id, text, repeat, createdOn, tickedOn];
}
