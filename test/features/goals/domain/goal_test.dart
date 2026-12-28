import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppDate jan(int day) => AppDate(2027, 1, day);
  Goal goal(GoalRepeat repeat, Set<AppDate> tickedOn) => Goal(
    id: 1,
    text: 'Call home',
    repeat: repeat,
    createdOn: jan(4),
    tickedOn: tickedOn,
  );
  Goal ticked(AppDate on) => goal(GoalRepeat.once, {on});

  test('a one-off goal leaves the day after it is ticked', () {
    expect(ticked(jan(5)).isVisibleOn(jan(5)), isTrue);
    expect(ticked(jan(5)).isVisibleOn(jan(6)), isFalse);
  });

  test('a one-off goal stays until it is ticked', () {
    expect(goal(GoalRepeat.once, {}).isVisibleOn(jan(30)), isTrue);
  });

  test('a daily goal always stays', () {
    expect(goal(GoalRepeat.daily, {jan(5)}).isVisibleOn(jan(6)), isTrue);
  });

  test('a clock moved back hides nothing', () {
    expect(ticked(jan(5)).isVisibleOn(jan(1)), isTrue);
    expect(goal(GoalRepeat.daily, {}).isVisibleOn(jan(1)), isTrue);
  });
}
