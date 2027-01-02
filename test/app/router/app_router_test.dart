import 'dart:async';

import 'package:diya/app/injection.dart';
import 'package:diya/app/router/app_router.dart';
import 'package:diya/app/router/restore_scope.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_repositories.dart';
import '../../helpers/register.dart';
import '../../helpers/screen.dart';

void main() {
  late ValueNotifier<bool> hasBegun;
  late GoRouter router;

  setUp(() {
    hasBegun = ValueNotifier(false);
    addTearDown(hasBegun.dispose);
    registerWith(
      plan: FakePlanRepository()..deliver(),
      journey: FakeJourneyRepository()..deliver(begun()),
    );
  });
  tearDown(getIt.reset);

  Widget app() => BlocProvider(
    create: (_) => MomentCubit(),
    child: RestoreScope(
      onRestore: (_) {},
      failure: null,
      child: MaterialApp.router(
        theme: AppTheme.of(Prahar.yaman),
        routerConfig: router,
      ),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    router = createRouter(hasBegun: hasBegun, totalDays: 23);
    addTearDown(router.dispose);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
  }

  Future<void> openBegun(WidgetTester tester) {
    hasBegun.value = true;
    return open(tester);
  }

  String path() => router.state.uri.path;

  Finder title(String text) => find.descendant(
    of: find.byType(SingleChildScrollView),
    matching: find.text(text),
  );

  testWidgets('a new install lands on the first launch screen', (tester) async {
    await open(tester);
    expect(find.byType(StartPage), findsOneWidget);
    expect(path(), '/start');
  });

  testWidgets('with no journey every path leads to first launch', (
    tester,
  ) async {
    await open(tester);
    for (final to in ['/plan', '/days/4', '/days/99', '/close', '/nowhere']) {
      router.go(to);
      await tester.pumpAndSettle();
      expect(path(), '/start', reason: to);
    }
  });

  testWidgets('starting the journey moves on to Today', (tester) async {
    await open(tester);
    hasBegun.value = true;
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
      for (final to in [
        '/days/$day',
        '/days/$day/verse',
        '/days/$day/sit/d08-build',
      ]) {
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
    final list = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Scrollable),
    );
    ScrollPosition position() =>
        tester.state<ScrollableState>(list.first).position;

    await tester.drag(list, const Offset(0, -60));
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
    for (final to in [
      '/days/8',
      '/days/8/verse',
      '/days/4/sit/d04-build',
      '/pond',
      '/close',
    ]) {
      router.go('/goals');
      await tester.pumpAndSettle();
      unawaited(router.push(to));
      await tester.pumpAndSettle();
      expect(find.text('Record'), findsNothing, reason: to);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(title('Your own goals'), findsOneWidget, reason: to);
      expect(find.text('Record'), findsOneWidget, reason: to);
    }
  });

  testWidgets('opening a day outside the plan from a tab is harmless', (
    tester,
  ) async {
    await openBegun(tester);
    unawaited(router.push('/days/99'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('a lamp that is not in the plan goes back to the tab', (
    tester,
  ) async {
    await openBegun(tester);
    unawaited(router.push('/days/4/sit/gone'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(path(), '/today');
  });

  testWidgets('the first frame already shows the right page', (tester) async {
    hasBegun.value = true;
    router = createRouter(hasBegun: hasBegun, totalDays: 23);
    addTearDown(router.dispose);
    await tester.pumpWidget(app());
    expect(find.byType(TodayPage), findsOneWidget);
  });
}
