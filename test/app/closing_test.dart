import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/close_day_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/plan_days.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;
  late DateTime now;
  final field = find.byType(EditableText);

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_closing');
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
      await tester.pumpAndSettle();
    }
  }

  Future<void> launch(WidgetTester tester) async {
    await getIt.reset();
    await configureDependencies(openDatabase: () => NativeDatabase(file));
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
  }

  Future<void> beginOn(WidgetTester tester, int day) async {
    await tester.runAsync(() async {
      await configureDependencies(openDatabase: () => NativeDatabase(file));
      await getIt<JourneyRepository>().start(
        firstDay: day,
        on: AppDate.of(now),
      );
      await getIt<AppDatabase>().close();
    });
    await launch(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Moves the clock, and lets the app notice.
  Future<void> moveTo(WidgetTester tester, DateTime time) async {
    now = time;
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester, {String? line, int more = 0}) async {
    await tap(tester, find.text('Close the day'));
    for (var i = 0; i < more; i++) {
      await tap(tester, find.bySemanticsLabel('More hours'));
    }
    if (line != null) await tester.enterText(field, line);
    await tap(tester, find.byType(DiyaButton));
    expect(find.byType(CloseDayPage), findsNothing);
  }

  /// Plan will lead here, once it is built.
  Future<void> openPage(WidgetTester tester, int day) async {
    GoRouter.of(tester.element(find.byType(TodayPage)))
        .push<void>(DayRoute(day).location)
        .ignore();
    await settle(tester);
  }

  Future<void> reopen(WidgetTester tester, int day) async {
    await openPage(tester, day);
    await tap(tester, find.text('Reopen this day'));
    expect(find.byType(DayPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
  }

  Future<JourneyProgress> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => getIt<JourneyRepository>().watch().first))!;

  void expectLit(WidgetTester tester, String text, {required bool isLit}) =>
      expect(
        tester.getSemantics(find.text(text)),
        isSemantics(hasToggledState: true, isToggled: isLit),
        reason: text,
      );

  Future<void> atNow(DateTime start, Future<void> Function() run) {
    now = start;
    return withClock(Clock(() => now), run);
  }

  testWidgets(
    'after closing, Today rests until begun or morning',
    (tester) => atNow(DateTime(2027, 1, 31, 22), () async {
      await beginOn(tester, 8);
      await close(tester);
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      await tap(tester, find.text('Begin Spectrum now'));
      expect(find.text('Day 9 of 23'), findsOneWidget);
      expect(find.text('One day ahead, ends 14 February'), findsOneWidget);

      // Past midnight and into a new month, but not yet a new day.
      await moveTo(tester, DateTime(2027, 2, 1, 1, 30));
      await close(tester);
      expect(find.text('Spectrum is closed.'), findsOneWidget);
      expect(
        (await stored(tester)).logs[9]!.closedOn,
        const AppDate(2027, 1, 31),
      );
      await moveTo(tester, DateTime(2027, 2, 1, 3, 59));
      expect(find.text('Spectrum is closed.'), findsOneWidget);
      await moveTo(tester, DateTime(2027, 2, 1, 4));
      expect(find.text('Day 10 of 23'), findsOneWidget);
    }),
  );

  testWidgets(
    'a day closed late on New Year’s Eve rests until 4 am',
    (tester) => atNow(DateTime(2027, 1, 1, 3, 30), () async {
      await beginOn(tester, 4);
      await close(tester);
      expect(
        (await stored(tester)).logs[4]!.closedOn,
        const AppDate(2026, 12, 31),
      );
      await moveTo(tester, DateTime(2027, 1, 1, 4));
      expect(find.text('Day 5 of 23'), findsOneWidget);
      expect(find.text('On time, ends 19 January'), findsOneWidget);
    }),
  );

  testWidgets(
    'everything is kept through a restart after each step',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOn(tester, 8);
      await tap(tester, find.text('Build SyncKit'));
      await close(tester, line: ' It syncs. ', more: 3);
      await restart(tester);
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      expect(
        find.text('Or rest. It opens by itself in the morning.'),
        findsOneWidget,
      );
      final log = (await stored(tester)).logs[8]!;
      expect(
        (log.hours, log.line, log.snapshot),
        (11, 'It syncs.', planDay(8)),
      );
      expect(log.unlit, hasLength(4));

      await tap(tester, find.text('Begin Spectrum now'));
      await restart(tester);
      expect(find.text('Day 9 of 23'), findsOneWidget);
      final lamp = planDay(9).targets[2].text;
      await tap(tester, find.text(lamp));
      await restart(tester);

      await openPage(tester, 8);
      await tester.enterText(field, 'written while reopening');
      await tap(tester, find.text('Reopen this day'));
      expect(find.text('Day 8 of 23'), findsOneWidget);
      await restart(tester);
      expect(find.text('Day 8 of 23'), findsOneWidget);
      expectLit(tester, 'Build SyncKit', isLit: true);
      expectLit(tester, 'Push to GitHub', isLit: false);
      expect((await stored(tester)).notes[8], 'written while reopening');

      await tap(tester, find.text('Push to GitHub'));
      await tap(tester, find.text('Close the day'));
      expect(find.text('11'), findsOneWidget);
      expect(tester.widget<EditableText>(field).controller.text, 'It syncs.');
      expect(find.textContaining('Three lamps are'), findsOneWidget);
      await tap(tester, find.byType(DiyaButton));
      await restart(tester);
      // Day 9 was begun early, and now waits again. Its lamp is still lit.
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      await moveTo(tester, DateTime(2027, 1, 9, 9));
      expect(find.text('Day 9 of 23'), findsOneWidget);
      expectLit(tester, lamp, isLit: true);
    }),
  );

  testWidgets(
    'what was typed waits while a forgotten lamp is lit',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOn(tester, 8);
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.bySemanticsLabel('Fewer hours'));
      await tester.enterText(field, 'Nearly');
      await tap(tester, find.text('Not yet'));
      await tap(tester, find.text('Read'));
      await tap(tester, find.text('Close the day'));
      expect(find.textContaining('Four lamps are'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(tester.widget<EditableText>(field).controller.text, 'Nearly');
      // The day it belongs to is closed, so it does not come back.
      await tap(tester, find.byType(DiyaButton));
      await tap(tester, find.text('Begin Spectrum now'));
      await tap(tester, find.text('Close the day'));
      expect(find.text('8'), findsOneWidget);
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
    }),
  );

  testWidgets(
    'Day 23 can be reopened, and finishes when closed again',
    (tester) => atNow(DateTime(2027, 1, 23, 20), () async {
      await beginOn(tester, 23);
      await close(tester, line: 'Home.');
      await restart(tester);
      expect(find.text('Homecoming is closed.'), findsOneWidget);

      await moveTo(tester, DateTime(2027, 1, 25, 10));
      await reopen(tester, 23);
      await restart(tester);
      expect(find.text('Day 23 of 23'), findsOneWidget);
      expect(find.text('Two days behind, ends 25 January'), findsOneWidget);
      await close(tester);
      await restart(tester);
      expect(find.text('Homecoming is closed.'), findsOneWidget);
      final log = (await stored(tester)).logs[23]!;
      expect((log.line, log.closedOn), ('Home.', const AppDate(2027, 1, 25)));

      await tap(tester, find.text('See the whole record'));
      final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
      expect(router.state.uri.path, '/record');
    }),
  );

  testWidgets(
    'reopening leads to Today from any tab',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOn(tester, 8);
      await close(tester);
      await tap(tester, find.text('Plan'));
      final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
      expect(router.state.uri.path, '/plan');
      router.push<void>(const DayRoute(8).location).ignore();
      await settle(tester);
      await tap(tester, find.text('Reopen this day'));
      expect(router.state.uri.path, '/today');
      expect(find.byType(DayPage), findsNothing);
      expect(find.text('Day 8 of 23'), findsOneWidget);
    }),
  );

  testWidgets(
    'a refused save keeps the page and says so',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOn(tester, 8);
      await tester.runAsync(
        () => getIt<AppDatabase>().customStatement(
          'CREATE TRIGGER broken BEFORE INSERT ON day_logs '
          "BEGIN SELECT RAISE(ABORT, 'broken'); END",
        ),
      );
      await tap(tester, find.text('Close the day'));
      await tester.enterText(field, 'Kept');
      await tap(tester, find.byType(DiyaButton));
      expect(find.byType(CloseDayPage), findsOneWidget);
      expect(find.text('That could not be saved. Try again.'), findsOneWidget);
      expect(tester.widget<EditableText>(field).controller.text, 'Kept');
    }),
  );
}
