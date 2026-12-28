import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/database.dart';

void main() {
  late AppDatabase db;
  late GoalsRepository repo;

  AppDate jan(int day) => AppDate(2027, 1, day);

  setUp(() {
    db = memoryDatabase();
    repo = GoalsRepositoryImpl(GoalsLocalDataSource(db));
  });

  Future<Goal> single() async => (await repo.watch().first).single;

  test('there are no goals at first', () async {
    expect(await repo.watch().first, isEmpty);
  });

  test('a goal comes back as it was added', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.add('Call home', GoalRepeat.once, jan(5));

    expect(await repo.watch().first, [
      Goal(
        id: 1,
        text: 'Walk',
        repeat: GoalRepeat.daily,
        createdOn: jan(4),
        tickedOn: const {},
      ),
      Goal(
        id: 2,
        text: 'Call home',
        repeat: GoalRepeat.once,
        createdOn: jan(5),
        tickedOn: const {},
      ),
    ]);
  });

  test('goals keep the order they were added in', () async {
    // Neither the text nor the date may decide the order.
    await repo.add('b', GoalRepeat.daily, jan(9));
    await repo.add('c', GoalRepeat.once, jan(3));
    await repo.add('a', GoalRepeat.daily, jan(5));
    await repo.setTicked(3, jan(5), ticked: true);

    final goals = await repo.watch().first;

    expect(goals.map((goal) => goal.text), ['b', 'c', 'a']);
  });

  test('ticks belong to their goal and date', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.add('Read', GoalRepeat.daily, jan(4));
    await repo.setTicked(1, jan(4), ticked: true);
    await repo.setTicked(1, jan(5), ticked: true);
    await repo.setTicked(2, jan(5), ticked: true);
    await repo.setTicked(1, jan(5), ticked: false);

    final goals = await repo.watch().first;

    expect(goals.first.tickedOn, {jan(4)});
    expect(goals.last.tickedOn, {jan(5)});
  });

  test('ticking twice on one date is harmless', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.setTicked(1, jan(4), ticked: true);
    await repo.setTicked(1, jan(4), ticked: true);
    expect((await single()).tickedOn, {jan(4)});
  });

  test('removing hides the goal but keeps it and its ticks', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.setTicked(1, jan(4), ticked: true);
    await repo.remove(1, jan(6));

    expect(await repo.watch().first, isEmpty);
    final row = await db.select(db.goals).getSingle();
    expect(row.removedOn, jan(6));
    expect(await db.select(db.goalTicks).get(), hasLength(1));
  });

  test('removing one goal leaves the others', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.add('Read', GoalRepeat.daily, jan(4));
    await repo.remove(1, jan(6));

    expect((await single()).text, 'Read');
  });

  test('removing twice keeps the first date', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await repo.remove(1, jan(6));
    await repo.remove(1, jan(8));
    expect((await db.select(db.goals).getSingle()).removedOn, jan(6));
  });

  test('blank or long text is refused', () async {
    for (final text in ['', '   ', 'x' * 61]) {
      await expectLater(
        repo.add(text, GoalRepeat.daily, jan(4)),
        throwsCheckFailure,
      );
    }
    expect(await repo.watch().first, isEmpty);
  });

  test('ticking a goal that does not exist is refused', () async {
    await expectLater(
      repo.setTicked(9, jan(4), ticked: true),
      throwsMessage('FOREIGN KEY constraint failed'),
    );
  });

  test('a tick reaches a listener at once', () async {
    await repo.add('Walk', GoalRepeat.daily, jan(4));
    final seen = <Set<AppDate>>[];
    final subscription = repo.watch().listen(
      (goals) => seen.add(goals.single.tickedOn),
    );
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    await repo.setTicked(1, jan(4), ticked: true);
    await pumpEventQueue();

    expect(seen, [
      <AppDate>{},
      {jan(4)},
    ]);
  });

  test('each change is sent once, to every listener', () async {
    final stream = repo.watch();
    final counts = [<int>[], <int>[]];
    for (final seen in counts) {
      final subscription = stream.listen((goals) => seen.add(goals.length));
      addTearDown(subscription.cancel);
    }
    await pumpEventQueue();

    await repo.add('Walk', GoalRepeat.daily, jan(4));
    await pumpEventQueue();
    // Reported by the database as a change, although nothing differs.
    await db.customUpdate('UPDATE goals SET text = text', updates: {db.goals});
    await pumpEventQueue();

    expect(counts, [
      [0, 1],
      [0, 1],
    ]);
  });
}
