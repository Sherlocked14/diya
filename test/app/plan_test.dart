import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/pages/plan_page.dart';
import 'package:diya/features/plan/presentation/widgets/plan_day_tile.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';
import '../helpers/screen.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;
  late DateTime now;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_plan');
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
    await configureOffline(openDatabase: () => NativeDatabase(file));
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
  }

  Future<void> beginOnDay8(WidgetTester tester) async {
    await tester.runAsync(() async {
      await configureOffline(openDatabase: () => NativeDatabase(file));
      await getIt<JourneyRepository>().start(firstDay: 8, on: AppDate.of(now));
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

  Finder tile(int day) => find.byWidgetPredicate(
    (widget) => widget is PlanDayTile && widget.row.number == day,
  );
  Finder inTile(int day, String text) =>
      find.descendant(of: tile(day), matching: find.text(text));
  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(PlanPage),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;

  Future<void> atNow(DateTime start, Future<void> Function() run) {
    now = start;
    return withClock(Clock(() => now), run);
  }

  testWidgets(
    'a day closed too soon is reopened from Plan',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOnDay8(tester);
      for (final lamp in [
        'Read',
        'Practise the syntax',
        'Answer the question aloud',
      ]) {
        await tap(tester, find.text(lamp));
      }
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.byType(DiyaButton));

      await tap(tester, find.text('Plan'));
      const unlit = 'Left unlit: build SyncKit, push to GitHub';
      expect(inTile(8, unlit), findsOneWidget);
      expect(find.text('Open now'), findsNothing);
      expect(inTile(9, '9 January'), findsOneWidget);
      await restart(tester);
      await tap(tester, find.text('Plan'));
      expect(inTile(8, unlit), findsOneWidget);

      await tap(tester, tile(8));
      expect(find.byType(PlanPage), findsNothing);
      await tap(tester, find.text('Reopen this day'));
      expect(find.byType(DayPage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.text('Day 8 of 23'), findsOneWidget);

      await tap(tester, find.text('Plan'));
      expect(inTile(8, 'Open now'), findsOneWidget);
      expect(find.textContaining('Left unlit'), findsNothing);
      await restart(tester);
      await tap(tester, find.text('Plan'));
      expect(inTile(8, 'Open now'), findsOneWidget);
    }),
  );

  testWidgets(
    'the place in the list is kept, until the current day changes',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOnDay8(tester);
      await tap(tester, find.text('Plan'));
      final first = offset(tester);
      expect(first, greaterThan(0));
      await tester.drag(find.byType(PlanPage), const Offset(0, -150));
      await tester.pumpAndSettle();
      final chosen = offset(tester);
      expect(chosen, greaterThan(first));

      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Plan'));
      expect(offset(tester), chosen);
      await tester.tap(tile(12));
      await settle(tester);
      expect(find.byType(DayPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(offset(tester), chosen);

      // On another tab, while the next day opens.
      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.byType(DiyaButton));
      await tap(tester, find.text('Begin Spectrum now'));
      await tap(tester, find.text('Plan'));
      expect(inTile(9, 'Open now').hitTestable(), findsOneWidget);
      expect(offset(tester), isNot(chosen));
    }),
  );

  testWidgets(
    'the current day is in sight after a turn under a day’s page',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      setScreen(tester, const Size(360, 640));
      await beginOnDay8(tester);
      await tap(tester, find.text('Plan'));
      await tester.tap(tile(8));
      await settle(tester);
      expect(find.byType(DayPage), findsOneWidget);
      setScreen(tester, const Size(640, 360));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(inTile(8, 'Open now').hitTestable(), findsOneWidget);
    }),
  );

  testWidgets(
    'the current day is in sight after a turn while typing on Goals',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      setScreen(tester, const Size(360, 640));
      await beginOnDay8(tester);
      await tap(tester, find.text('Plan'));
      await tester.drag(find.byType(PlanPage), const Offset(0, 150));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Goals'));
      await tap(tester, find.byType(EditableText));
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await settle(tester);
      setScreen(tester, const Size(640, 360));
      await settle(tester);
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester);
      await tap(tester, find.text('Plan'));
      expect(inTile(8, 'Open now').hitTestable(), findsOneWidget);
    }),
  );

  testWidgets(
    'two quick taps open one page',
    (tester) => atNow(DateTime(2027, 1, 8, 20), () async {
      await beginOnDay8(tester);
      await tap(tester, find.text('Plan'));
      final at = tester.getCenter(tile(8));
      await tester.tapAt(at);
      await tester.tapAt(at);
      await settle(tester);
      expect(find.byType(DayPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(PlanPage), findsOneWidget);
    }),
  );
}
