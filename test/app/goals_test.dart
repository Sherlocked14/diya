import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/configure_offline.dart';
import '../helpers/database.dart';
import '../helpers/lifecycle.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;
  late DateTime now;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_goals');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
  });

  /// Lets the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> launch(WidgetTester tester) async {
    await getIt.reset();
    await configureOffline(openDatabase: () => NativeDatabase(file));
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
    await tap(tester, find.text('Goals'));
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
  }

  Future<void> begin(WidgetTester tester) async {
    await tester.runAsync(() async {
      await configureOffline(openDatabase: () => NativeDatabase(file));
      await getIt<JourneyRepository>().start(firstDay: 4, on: AppDate.of(now));
      await getIt<AppDatabase>().close();
    });
    await launch(tester);
  }

  Future<void> moveTo(WidgetTester tester, DateTime time) async {
    now = time;
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
  }

  Future<void> add(WidgetTester tester, String text, String choice) async {
    await tap(tester, find.text(choice));
    await tester.enterText(find.byType(EditableText), text);
    await tap(tester, find.byType(DiyaButton));
  }

  Finder row(String text) => find.textContaining(text, findRichText: true);

  void expectTicked(WidgetTester tester, String text, {required bool isOn}) =>
      expect(
        tester.getSemantics(row(text)),
        isSemantics(hasToggledState: true, isToggled: isOn),
        reason: text,
      );

  Future<List<Goal>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => getIt<GoalsRepository>().watch().first))!;

  Future<void> atNow(DateTime start, Future<void> Function() run) {
    now = start;
    return withClock(Clock(() => now), run);
  }

  testWidgets(
    'goals made before 4 am and ticked after it, through restarts',
    (tester) => atNow(DateTime(2027, 1, 2, 3, 59), () async {
      await begin(tester);
      await add(tester, ' Walk ', 'Every day');
      await add(tester, 'Call home', 'Just once');
      await moveTo(tester, DateTime(2027, 1, 2, 4, 1));
      await tap(tester, row('Walk, every day'));
      await tap(tester, row('Call home'));
      await restart(tester);
      expectTicked(tester, 'Walk', isOn: true);
      expectTicked(tester, 'Call home', isOn: true);
      final [walk, call] = await stored(tester);
      expect(walk.text, 'Walk');
      for (final goal in [walk, call]) {
        expect(goal.createdOn, const AppDate(2027, 1, 1));
        expect(goal.tickedOn, {const AppDate(2027, 1, 2)});
      }

      await moveTo(tester, DateTime(2027, 1, 3, 4));
      expectTicked(tester, 'Walk', isOn: false);
      expect(row('Call home'), findsNothing);
      await restart(tester);
      expectTicked(tester, 'Walk', isOn: false);
      expect(row('Call home'), findsNothing);
    }),
  );

  testWidgets(
    'a removal is kept, and Undo leaves no trace',
    (tester) => atNow(DateTime(2027, 1, 1, 10), () async {
      await begin(tester);
      for (final text in ['One', 'Two', 'Three']) {
        await add(tester, text, 'Every day');
      }
      await tap(tester, row('Two'));

      await tester.longPress(row('Two'));
      await settle(tester);
      expect(row('Two'), findsNothing);
      await tap(tester, find.text('Undo'));
      expectTicked(tester, 'Two', isOn: true);

      await tester.longPress(row('Two'));
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect((await stored(tester)).map((goal) => goal.text), ['One', 'Three']);

      // A removal is safe as soon as the app is out of sight.
      await tester.longPress(row('One'));
      await tester.pump();
      leaveAndComeBack(tester);
      await settle(tester);
      expect((await stored(tester)).map((goal) => goal.text), ['Three']);
      expect(find.text('Undo').hitTestable(), findsNothing);
      await restart(tester);
      expect(row('Three'), findsOneWidget);
      expect(row('One'), findsNothing);
    }),
  );

  testWidgets(
    'a goal the database refuses to add or remove stays where it was',
    (tester) => atNow(DateTime(2027, 1, 1, 10), () async {
      const failure = 'That could not be saved. Try again.';
      await begin(tester);
      await add(tester, 'Walk', 'Every day');
      await tester.runAsync(
        () => failOn(getIt<AppDatabase>(), 'BEFORE UPDATE ON goals'),
      );
      await tester.longPress(row('Walk'));
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(row('Walk'), findsOneWidget);
      expect(find.text(failure), findsOneWidget);

      await tester.runAsync(
        () => getIt<AppDatabase>().customStatement('DROP TRIGGER broken'),
      );
      await tester.runAsync(
        () => failOn(getIt<AppDatabase>(), 'BEFORE INSERT ON goals'),
      );
      await add(tester, 'Swim', 'Every day');
      expect(find.text(failure), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Swim',
      );
      expect(await stored(tester), hasLength(1));
    }),
  );

  testWidgets(
    'what is typed waits while another tab is open',
    (tester) => atNow(DateTime(2027, 1, 1, 10), () async {
      await begin(tester);
      await tap(tester, find.text('Just once'));
      await tester.enterText(find.byType(EditableText), 'Half a tho');
      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Goals'));
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Half a tho',
      );
      expect(
        tester.getSemantics(find.text('Just once')),
        isSemantics(isSelected: true),
      );
    }),
  );
}
