import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/day_state.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/database.dart';
import '../helpers/fake_repositories.dart';
import '../helpers/plan_days.dart';

/// Today and the day's page side by side, on the real database.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final lamp = planDay(8).targets.first;
  final items = [for (final item in planDay(8).reading) item.id];

  late AppDatabase db;
  late JourneyRepositoryImpl repository;
  late FakePlanRepository plan;
  late TodayCubit today;

  Future<void> settle() => pumpEventQueue(times: 200);

  setUp(() async {
    db = memoryDatabase();
    repository = JourneyRepositoryImpl(
      JourneyLocalDataSource(db),
      const PlanDayCodecImpl(),
    );
    await repository.start(firstDay: 8, on: const AppDate(2027, 1, 1));
    plan = FakePlanRepository()..deliver();
    final moment = withClock(
      Clock.fixed(DateTime(2027, 1, 1, 10)),
      MomentCubit.new,
    );
    addTearDown(moment.close);
    today = TodayCubit(
      plan,
      repository,
      BeginNextDay(plan, repository),
      moment,
    );
    addTearDown(today.close);
    await settle();
  });

  DayCubit openDay() {
    final day = DayCubit(plan, repository, ReopenDay(repository), 8);
    addTearDown(day.close);
    return day;
  }

  bool isLit() => (today.state as TodayOpen).lit.first;
  Set<String> ticked(DayCubit day) => (day.state as DayReady).read;

  test(
    'ticking the last item lights Read, and unticking puts it out',
    () async {
      final day = openDay();
      await settle();
      for (final item in items) {
        expect(isLit(), isFalse);
        day.toggleRead(item);
        await settle();
      }
      expect(isLit(), isTrue);
      day.toggleRead(items[1]);
      await settle();
      expect(isLit(), isFalse);
      expect(ticked(day), {items[0], items[2]});
    },
  );

  test('the Read lamp ticks and unticks the whole page', () async {
    final day = openDay();
    await settle();
    today.toggleTarget(lamp);
    await settle();
    expect(ticked(day), items.toSet());
    today.toggleTarget(lamp);
    await settle();
    expect(ticked(day), isEmpty);
  });

  test('quick changes on one and then the other keep the last', () async {
    final day = openDay();
    await settle();
    today
      ..toggleTarget(lamp)
      ..toggleTarget(lamp)
      ..toggleTarget(lamp);
    items.forEach(day.toggleRead);
    await settle();
    expect(ticked(day), items.toSet());
    expect(isLit(), isTrue);

    items.forEach(day.toggleRead);
    expect(today.toggleTarget(lamp), isFalse);
    await settle();
    expect(ticked(day), isEmpty);
    expect(isLit(), isFalse);

    // Neither is left with an old wish that would turn its next tap around.
    expect(day.toggleRead(items.first), isTrue);
    await settle();
    expect(today.toggleTarget(lamp), isTrue);
    await settle();
    expect(ticked(day), items.toSet());
  });

  test(
    'a tick on a page opened during a save leaves Today no old wish',
    () async {
      // The quickest anyone could be: the page is opened before the lamp is
      // saved, and an item is unticked as soon as it is drawn.
      expect(today.toggleTarget(lamp), isTrue);
      final day = openDay();
      await day.stream.first;
      expect(ticked(day), items.toSet());
      expect(day.toggleRead(items.first), isFalse);
      await settle();
      expect(isLit(), isFalse);
      expect(today.toggleTarget(lamp), isTrue);
      await settle();
      expect(isLit(), isTrue);
      expect(ticked(day), items.toSet());
    },
  );

  test('a page opened again at once has the note it was closed with', () async {
    final first = openDay();
    await settle();
    first.noteChanged(' typed\n\n');
    unawaited(first.close());
    final second = openDay();
    await second.stream.first;
    expect((second.state as DayReady).note, ' typed\n\n');
  });

  test('a page opened again during a save has the newest note', () async {
    final folder = Directory.systemTemp.createTempSync('diya_reading');
    addTearDown(() => folder.deleteSync(recursive: true));
    for (var run = 0; run < 5; run++) {
      // On another isolate, as on the phone.
      final file = File('${folder.path}/$run.sqlite');
      final db = AppDatabase(NativeDatabase.createInBackground(file));
      final repository = JourneyRepositoryImpl(
        JourneyLocalDataSource(db),
        const PlanDayCodecImpl(),
      );
      await repository.start(firstDay: 8, on: const AppDate(2027, 1, 1));
      final first = DayCubit(plan, repository, ReopenDay(repository), 8);
      await first.stream.first;
      first.noteChanged('Buy milk');
      unawaited(first.flush());
      first.noteChanged('Buy milk and bread');
      unawaited(first.close());

      final second = DayCubit(plan, repository, ReopenDay(repository), 8);
      final shown = await second.stream.first;
      expect((shown as DayReady).note, 'Buy milk and bread', reason: '$run');
      await second.close();
      await db.close();
    }
  });
}
