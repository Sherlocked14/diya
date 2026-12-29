import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/goals/presentation/pages/goals_page.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/pages/plan_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/configure_offline.dart';
import '../helpers/fake_goals_repository.dart';
import '../helpers/haptics.dart';
import '../helpers/screen.dart';

/// These use the real repositories and wiring, and a database in memory.
void main() {
  setUp(() => addTearDown(getIt.reset));

  /// Lets a page slide into place, and the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Starts low on the page, clear of the field for a new goal.
  Future<void> swipe(WidgetTester tester, {required bool left}) async {
    await tester.flingFrom(
      Offset(left ? 300 : 100, 650),
      Offset(left ? -150 : 150, 0),
      1500,
    );
    await settle(tester);
  }

  /// Opens the app on [day], the first day of the journey.
  Future<void> launch(
    WidgetTester tester, {
    int day = 4,
    GoalsRepository? goals,
  }) async {
    setScreen(tester, const Size(400, 800));
    await tester.runAsync(() async {
      await configureOffline();
      if (goals != null) {
        await getIt.unregister<GoalsRepository>();
        getIt.registerSingleton(goals);
      }
      await getIt<JourneyRepository>().start(
        firstDay: day,
        on: const AppDate(2027, 1, 1),
      );
    });
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  void testApp(String name, Future<void> Function(WidgetTester) run) =>
      testWidgets(
        name,
        (tester) =>
            withClock(Clock.fixed(DateTime(2027, 1, 1, 10)), () => run(tester)),
      );

  void expectOpen(WidgetTester tester, Type page, String tab) {
    expect(tester.getTopLeft(find.byType(page)), Offset.zero);
    expect(
      tester.getSemantics(find.text(tab).last),
      isSemantics(isSelected: true),
    );
  }

  testApp('a swipe opens the next tab, with one tick', (tester) async {
    await launch(tester);
    final felt = recordHaptics(tester);
    await swipe(tester, left: true);
    expectOpen(tester, PlanPage, 'Plan');
    expect(felt, [tick]);

    await swipe(tester, left: false);
    expectOpen(tester, TodayPage, 'Today');
    expect(felt, [tick, tick]);
  });

  testApp('the tab dragged in is never blank', (tester) async {
    await launch(tester);
    final finger = await tester.startGesture(const Offset(300, 300));
    await finger.moveBy(const Offset(-20, 0));
    await finger.moveBy(const Offset(-130, 0));
    await tester.pump();
    expect(find.text('Twenty-three days'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(PlanPage)).dx, lessThan(400));
    // The list is there before it is shown, while it looks for its place.
    final list = find.descendant(
      of: find.byType(PlanPage),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(list.first).opacity, 1);
    await finger.up();
    await settle(tester);
    expectOpen(tester, TodayPage, 'Today');
  });

  testApp('a removed goal can still be undone after a swipe away and back', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.text('Goals'));
    await tester.enterText(find.byType(EditableText), 'Walk');
    await tap(tester, find.byType(DiyaButton));
    final goal = find.textContaining('Walk', findRichText: true);
    await tester.longPress(goal);
    await settle(tester);
    expect(goal, findsNothing);

    await swipe(tester, left: false);
    expectOpen(tester, PlanPage, 'Plan');
    await swipe(tester, left: true);
    await tap(tester, find.text('Undo'));
    expect(goal, findsOneWidget);
  });

  testApp('swiping away from a new goal puts the keyboard away', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.text('Goals'));
    await tester.enterText(find.byType(EditableText), 'Half a tho');
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    await swipe(tester, left: false);
    expectOpen(tester, PlanPage, 'Plan');
    expect(tester.testTextInput.isVisible, isFalse);

    await swipe(tester, left: true);
    expect(find.text('Half a tho'), findsOneWidget);
  });

  testApp('dragging inside the goal field does not change tab', (tester) async {
    await launch(tester);
    await tap(tester, find.text('Goals'));
    await tester.enterText(find.byType(EditableText), 'Some words in a goal');
    await settle(tester);
    await tester.drag(find.byType(EditableText), const Offset(-300, 0));
    await settle(tester);
    expectOpen(tester, GoalsPage, 'Goals');
  });

  testApp('turning the phone keeps the tab', (tester) async {
    await launch(tester);
    await tap(tester, find.text('Goals'));
    setScreen(tester, const Size(800, 400));
    await settle(tester);
    expectOpen(tester, GoalsPage, 'Goals');
    expect(tester.getSize(find.byType(GoalsPage)).width, 800);
  });

  testApp('Plan finds its day after the phone was turned on Record', (
    tester,
  ) async {
    final openDay = find.textContaining('Open now', findRichText: true);
    await launch(tester, day: 12);
    setScreen(tester, const Size(800, 400));
    await settle(tester);
    await tap(tester, find.text('Plan'));
    final place = tester.getTopLeft(openDay);

    setScreen(tester, const Size(400, 800));
    await settle(tester);
    await tap(tester, find.text('Record'));
    setScreen(tester, const Size(800, 400));
    await settle(tester);
    await tap(tester, find.text('Plan'));
    expect(tester.getTopLeft(openDay), place);
  });

  testApp('a tab that cannot be read does not stop the others', (tester) async {
    await launch(tester, goals: FakeGoalsRepository()..fail());
    expectOpen(tester, TodayPage, 'Today');
    await swipe(tester, left: true);
    expectOpen(tester, PlanPage, 'Plan');
    await swipe(tester, left: true);
    expect(find.bySemanticsLabel('Try again'), findsOneWidget);
  });

  testApp("a day's page cannot be swiped away", (tester) async {
    await launch(tester);
    await tap(tester, find.text('Plan'));
    await tester.tapAt(tester.getCenter(find.textContaining('Open now')));
    await settle(tester);
    expect(find.byType(DayPage), findsOneWidget);
    for (final left in [true, false]) {
      await swipe(tester, left: left);
      expect(tester.getTopLeft(find.byType(DayPage)), Offset.zero);
    }
    await tester.binding.handlePopRoute();
    await settle(tester);
    expectOpen(tester, PlanPage, 'Plan');
  });
}
