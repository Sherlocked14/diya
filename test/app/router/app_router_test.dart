import 'dart:async';

import 'package:diya/app/injection.dart';
import 'package:diya/app/router/app_router.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_repositories.dart';
import '../../helpers/lifecycle.dart';
import '../../helpers/screen.dart';

void main() {
  late FakeJourneyRepository journey;
  late GoRouter router;

  setUp(() {
    journey = FakeJourneyRepository();
    getIt
      ..registerSingleton<PlanRepository>(FakePlanRepository()..deliver())
      ..registerSingleton(StartJourney(journey));
  });
  tearDown(getIt.reset);

  Future<void> open(WidgetTester tester) async {
    router = createRouter(journey: journey, totalDays: 23);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.of(Prahar.yaman),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openBegun(WidgetTester tester) {
    journey.deliver(begun());
    return open(tester);
  }

  String path() => router.state.uri.path;

  Finder title(String text) => find.descendant(
    of: find.byType(SingleChildScrollView),
    matching: find.text(text),
  );

  testWidgets('a new install lands on the first launch screen', (tester) async {
    journey.deliver(null);
    await open(tester);
    expect(find.byType(StartPage), findsOneWidget);
    expect(path(), '/start');
  });

  testWidgets('with no journey every path leads to first launch', (
    tester,
  ) async {
    journey.deliver(null);
    await open(tester);
    for (final to in ['/plan', '/days/4', '/days/99', '/close', '/nowhere']) {
      router.go(to);
      await tester.pumpAndSettle();
      expect(path(), '/start', reason: to);
    }
  });

  testWidgets('starting the journey moves on to Today', (tester) async {
    journey.deliver(null);
    await open(tester);
    journey.deliver(begun());
    await tester.pumpAndSettle();
    expect(find.byType(StartPage), findsNothing);
    expect(path(), '/today');
  });

  testWidgets('a started journey cannot go back to it', (tester) async {
    await openBegun(tester);
    expect(path(), '/today');
    router.go('/start');
    await tester.pumpAndSettle();
    expect(find.byType(StartPage), findsNothing);
    expect(path(), '/today');
  });

  testWidgets('a day outside the plan goes to Today', (tester) async {
    await openBegun(tester);
    for (final day in ['0', '-1', '24', '99', 'abc', '4.5', '%20']) {
      for (final to in ['/days/$day', '/days/$day/verse']) {
        router.go('/plan');
        await tester.pumpAndSettle();
        router.go(to);
        await tester.pumpAndSettle();
        expect(path(), '/today', reason: to);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('every day of the plan has its page and its verse', (
    tester,
  ) async {
    await openBegun(tester);
    for (final day in [1, 23]) {
      for (final to in [DayRoute(day).location, VerseRoute(day).location]) {
        router.go(to);
        await tester.pumpAndSettle();
        expect(path(), to);
      }
    }
  });

  testWidgets('an unknown path goes to Today', (tester) async {
    await openBegun(tester);
    for (final to in ['/', '/nowhere', '/days', '/today/more']) {
      router.go('/plan');
      await tester.pumpAndSettle();
      router.go(to);
      await tester.pumpAndSettle();
      expect(path(), '/today', reason: to);
    }
  });

  testWidgets('a path given by whoever opened the app is ignored', (
    tester,
  ) async {
    tester.platformDispatcher.defaultRouteNameTestValue = '/days/5';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await openBegun(tester);
    expect(path(), '/today');
  });

  testWidgets('switching tabs keeps the scroll position', (tester) async {
    setScreen(tester, const Size(320, 160), textScale: 2);
    await openBegun(tester);
    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;

    await tester.drag(find.byType(Scrollable), const Offset(0, -20));
    await tester.pumpAndSettle();
    final offset = position().pixels;
    expect(offset, greaterThan(0));

    await tester.tap(find.text('Goals').last);
    await tester.pumpAndSettle();
    expect(path(), '/goals');
    expect(position().pixels, 0);

    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    expect(path(), '/today');
    expect(position().pixels, offset);
  });

  testWidgets('a covered page hides the tabs, and back returns to the tab', (
    tester,
  ) async {
    await openBegun(tester);
    for (final to in ['/days/8', '/days/8/verse', '/close']) {
      router.go('/goals');
      await tester.pumpAndSettle();
      unawaited(router.push(to));
      await tester.pumpAndSettle();
      expect(find.text('Record'), findsNothing, reason: to);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(title('Goals'), findsOneWidget, reason: to);
      expect(find.text('Record'), findsOneWidget, reason: to);
    }
  });

  testWidgets('progress on a covered page leaves it open', (tester) async {
    await openBegun(tester);
    unawaited(router.push('/days/8'));
    await tester.pumpAndSettle();
    journey.deliver(begun(firstDay: 5));
    await tester.pumpAndSettle();
    expect(title('Day 8'), findsOneWidget);
  });

  testWidgets('opening a day outside the plan from a tab is harmless', (
    tester,
  ) async {
    await openBegun(tester);
    unawaited(router.push('/days/99'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(title('Today'), findsOneWidget);
  });

  group('a journey that cannot be read', () {
    testWidgets('never leads to first launch', (tester) async {
      journey.fail();
      await open(tester);
      expect(find.byType(StartPage), findsNothing);

      journey.deliver(begun());
      await tester.pumpAndSettle();
      expect(path(), '/today');
    });

    testWidgets('is read again until it answers once', (tester) async {
      journey.fail();
      await open(tester);
      final reads = journey.reads;
      await tester.pump(const Duration(seconds: 1));
      expect(journey.reads, greaterThan(reads));
      expect(journey.listeners, 1);
    });

    testWidgets('keeps the last good value and is read again on return', (
      tester,
    ) async {
      await openBegun(tester);
      router.go('/plan');
      await tester.pumpAndSettle();
      journey.fail();
      await tester.pump(const Duration(seconds: 5));
      expect(path(), '/plan');
      expect(journey.reads, 1);

      leaveAndComeBack(tester);
      await tester.pumpAndSettle();
      expect(journey.reads, 2);
      expect(journey.listeners, 1);
      expect(path(), '/plan');
    });
  });

  testWidgets('a healthy journey is not read again on return', (tester) async {
    await openBegun(tester);
    leaveAndComeBack(tester);
    await tester.pumpAndSettle();
    expect(journey.reads, 1);
  });

  testWidgets('the router stops following the journey with the app', (
    tester,
  ) async {
    journey.fail();
    final router = createRouter(journey: journey, totalDays: 23);
    await tester.pump();
    expect(journey.listeners, 1);
    router.dispose();
    await tester.pump(const Duration(seconds: 5));
    leaveAndComeBack(tester);
    expect(journey.listeners, 0);
    expect(journey.reads, 1);
  });
}
