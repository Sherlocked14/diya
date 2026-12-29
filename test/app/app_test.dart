import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/fonts.dart';
import '../helpers/lifecycle.dart';
import '../helpers/pump_diya.dart';
import '../helpers/register.dart';
import '../helpers/screen.dart';

final Finder _failure = find.text('Diya could not open your progress');
final Finder _tabs = find.text('Record');

void main() {
  late FakeJourneyRepository journey;
  late FakePlanRepository plan;

  setUpAll(loadFonts);
  setUp(() {
    journey = FakeJourneyRepository();
    plan = FakePlanRepository();
    registerWith(plan: plan, journey: journey);
  });
  tearDown(getIt.reset);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const DiyaApp());
    // Once for the answers, and once for the page that they lead to.
    await tester.pump();
    await tester.pump();
  }

  bool isShown(WidgetTester tester) => tester.binding.sendFramesToEngine;

  bool canRetry(WidgetTester tester) =>
      tester
          .getSemantics(find.bySemanticsLabel('Try again'))
          .flagsCollection
          .isEnabled ==
      Tristate.isTrue;

  group('opening', () {
    testWidgets('nothing is drawn until the plan and journey have loaded', (
      tester,
    ) async {
      final loading = Completer<void>();
      plan.onLoad = (_) => loading.future;
      await open(tester);
      expect(isShown(tester), isFalse);

      journey.deliver(begun());
      await tester.pump();
      expect(isShown(tester), isFalse);

      plan.deliver();
      await tester.pumpAndSettle();
      expect(isShown(tester), isTrue);
      expect(_tabs, findsOneWidget);
    });

    for (final (name, answer, page) in <(String, void Function(), Finder)>[
      ('first launch', () => journey.deliver(null), find.text('Begin')),
      ('Today', () => journey.deliver(begun()), _tabs),
      ('the failure page', () => journey.fail(), _failure),
    ]) {
      testWidgets('the first frame drawn is already $name', (tester) async {
        answer();
        await tester.pumpWidget(const DiyaApp());
        for (var i = 0; i < 10 && !isShown(tester); i++) {
          await tester.pump();
        }
        expect(isShown(tester), isTrue);
        await tester.pump();
        expect(page, findsOneWidget);
      });
    }

    testWidgets(
      'until Today is drawn only it reads the journey, then Plan too',
      (tester) async {
        journey.deliver(begun());
        await tester.pumpWidget(const DiyaApp());
        for (var i = 0; i < 10 && !isShown(tester); i++) {
          await tester.pump();
        }
        // The first frame that the owner sees.
        await tester.pump();
        // Opening the app is the other one.
        expect(journey.reads, 2);

        await tester.pumpAndSettle();
        expect(journey.reads, 3);
        expect(journey.listeners, 3);
      },
    );

    testWidgets('closing the app while it loads leaves no frame held', (
      tester,
    ) async {
      await open(tester);
      await tester.pumpWidget(const SizedBox());
      expect(isShown(tester), isTrue);
    });

    testWidgets('content is drawn behind bars with light icons', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call);
          return null;
        },
      );
      journey.deliver(begun());
      await open(tester);
      expect(
        calls
            .singleWhere(
              (call) => call.method == 'SystemChrome.setEnabledSystemUIMode',
            )
            .arguments,
        'SystemUiMode.edgeToEdge',
      );
      final style = SystemChrome.latestStyle!;
      expect(style.statusBarIconBrightness, Brightness.light);
      expect(style.systemNavigationBarIconBrightness, Brightness.light);
      expect(style.statusBarColor, Colors.transparent);
      expect(style.systemNavigationBarColor, Colors.transparent);
    });
  });

  group('progress that cannot be opened', () {
    testWidgets('a journey that fails shows the failure page', (tester) async {
      journey.fail();
      await open(tester);
      expect(isShown(tester), isTrue);
      expect(_failure, findsOneWidget);
      expect(
        find.text(
          'Nothing has been changed. Try again, or restart your phone.',
        ),
        findsOneWidget,
      );
      expect(find.byType(StartPage), findsNothing);
      expect(journey.starts, isEmpty);
    });

    testWidgets('a plan that fails shows the failure page', (tester) async {
      journey.deliver(null);
      plan.onLoad = (_) async => throw StateError('broken');
      await open(tester);
      expect(isShown(tester), isTrue);
      expect(_failure, findsOneWidget);
      expect(find.byType(StartPage), findsNothing);
      expect(journey.starts, isEmpty);
    });

    testWidgets('trying again loads both again', (tester) async {
      journey.fail();
      await open(tester);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(plan.loads, 2);
      expect(journey.reads, 2);
      expect(journey.listeners, 1);
      expect(_failure, findsOneWidget);
      expect(canRetry(tester), isTrue);

      journey.deliver(begun());
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(_failure, findsNothing);
      expect(_tabs, findsOneWidget);
    });

    testWidgets('trying again waits for an answer, but not for ever', (
      tester,
    ) async {
      plan.onLoad = (_) async => throw StateError('broken');
      await open(tester);
      plan.onLoad = (_) => Completer<void>().future;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(_failure, findsOneWidget);
      expect(canRetry(tester), isFalse);
      expect(plan.listeners, 1);
      await tester.pump(const Duration(seconds: 10));
      expect(canRetry(tester), isTrue);
    });

    testWidgets('no answer in 10 seconds shows the failure page', (
      tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(milliseconds: 9900));
      expect(isShown(tester), isFalse);
      expect(_failure, findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(isShown(tester), isTrue);
      expect(_failure, findsOneWidget);
    });

    testWidgets('an answer after that moves on by itself', (tester) async {
      plan.onLoad = (_) => Completer<void>().future;
      await open(tester);
      await tester.pump(const Duration(seconds: 10));
      journey.deliver(begun());
      await tester.pumpAndSettle();
      expect(_failure, findsOneWidget);
      plan.deliver();
      await tester.pumpAndSettle();
      expect(_failure, findsNothing);
      expect(_tabs, findsOneWidget);
    });

    testWidgets('an error after a good value changes nothing', (tester) async {
      journey.deliver(begun());
      await open(tester);
      journey.fail();
      await tester.pump(const Duration(seconds: 11));
      expect(_failure, findsNothing);
      expect(_tabs, findsOneWidget);
    });

    testWidgets('the failure page fits a small screen at 2 times text', (
      tester,
    ) async {
      setScreen(tester, const Size(320, 480), textScale: 2);
      journey.fail();
      await open(tester);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.text('Try again'));
      expect(button.bottom, lessThanOrEqualTo(480));
    });
  });

  testWidgets('a save whose news is lost still moves on by itself', (
    tester,
  ) async {
    journey
      ..deliver(null)
      ..onStart = () async => journey.fail();
    await open(tester);
    await tester.tap(find.text('Begin'));
    await tester.pump();
    journey.deliverToNext(begun());
    expect(find.byType(StartPage), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(StartPage), findsNothing);
    expect(_tabs, findsOneWidget);
  });

  testWidgets('a save that finishes after 10 seconds still moves on', (
    tester,
  ) async {
    final saving = Completer<void>();
    journey
      ..deliver(null)
      ..onStart = () => saving.future.then((_) => journey.deliver(begun()));
    await open(tester);
    await tester.tap(find.text('Begin'));
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(find.text('That could not be saved. Try again.'), findsOneWidget);
    saving.complete();
    await tester.pumpAndSettle();
    expect(find.byType(StartPage), findsNothing);
    expect(_tabs, findsOneWidget);
  });

  group('looking for a newer plan', () {
    testWidgets('begins once the first screen is drawn', (tester) async {
      var framesDrawn = 0;
      void count(Duration _) {
        if (isShown(tester)) framesDrawn++;
        tester.binding.addPostFrameCallback(count);
      }

      tester.binding.addPostFrameCallback(count);
      final begins = <(int, int)>[];
      plan.onRefresh = () => begins.add((framesDrawn, _tabs.evaluate().length));
      journey.deliver(begun());
      await open(tester);
      await tester.pumpAndSettle();
      expect(begins, [(1, 1)]);
    });

    testWidgets('holds nothing up while it takes its time', (tester) async {
      plan.onRefresh = () => Completer<void>().future;
      journey.deliver(begun());
      await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      expect(plan.refreshes, 1);
    });

    testWidgets('never happens on the failure page', (tester) async {
      var now = DateTime(2027, 1, 4, 8);
      await withClock(Clock(() => now), () async {
        journey.fail();
        await open(tester);
        await tester.pumpAndSettle();
        now = now.add(const Duration(hours: 2));
        leaveAndComeBack(tester);
        await tester.pumpAndSettle();
        expect(_failure, findsOneWidget);
        expect(plan.refreshes, 0);

        journey.deliver(begun());
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(_tabs, findsOneWidget);
        expect(plan.refreshes, 1);
      });
    });

    testWidgets('happens again an hour later, until the app closes', (
      tester,
    ) async {
      var now = DateTime(2027, 1, 4, 8);
      await withClock(Clock(() => now), () async {
        journey.deliver(begun());
        await open(tester);
        await tester.pumpAndSettle();
        now = now.add(const Duration(hours: 1));
        leaveAndComeBack(tester);
        expect(plan.refreshes, 2);

        await tester.pumpWidget(const SizedBox());
        now = now.add(const Duration(hours: 1));
        leaveAndComeBack(tester);
        expect(plan.refreshes, 2);
      });
    });

    testWidgets('does not begin in an app that closed first', (tester) async {
      journey.deliver(begun());
      await tester.pumpWidget(const DiyaApp());
      while (!isShown(tester)) {
        await tester.pump();
      }
      final before = plan.refreshes;
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(plan.refreshes, before);
    });
  });

  group('the hour', () {
    /// The wall as it is painted, not only as the theme has it.
    Color wall(WidgetTester tester) => tester
        .renderObject<RenderPhysicalModel>(
          find.ancestor(of: _tabs, matching: find.byType(PhysicalModel)).last,
        )
        .color;

    /// Opens Today at 8:59 in the morning, then lets the clock reach 9.
    Future<void> crossNine(WidgetTester tester, void Function() check) async {
      var now = DateTime(2027, 1, 4, 8, 59);
      await withClock(Clock(() => now), () async {
        journey.deliver(begun());
        await open(tester);
        await tester.pumpAndSettle();
        expect(wall(tester), DiyaColors.of(Prahar.bhairav).wall);
        now = DateTime(2027, 1, 4, 9);
        await tester.pump(const Duration(minutes: 1));
        await tester.pump();
        check();
      });
    }

    testWidgets('changes the colours over 900 ms', (tester) async {
      final from = DiyaColors.of(Prahar.bhairav).wall;
      final to = DiyaColors.of(Prahar.todi).wall;
      await crossNine(tester, () => expect(wall(tester), from));
      await tester.pump(const Duration(milliseconds: 850));
      expect(wall(tester), isNot(from));
      expect(wall(tester), isNot(to));
      await tester.pump(const Duration(milliseconds: 60));
      expect(wall(tester), to);
    });

    testWidgets('changes them at once when motion is reduced', (tester) async {
      setReduceMotion(tester, on: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await crossNine(tester, () {});
      expect(wall(tester), DiyaColors.of(Prahar.todi).wall);
    });
  });

  for (final isReduced in [true, false]) {
    testWidgets(
      'a new page ${isReduced ? 'appears at once' : 'moves in'} when motion '
      '${isReduced ? 'is' : 'is not'} reduced',
      (tester) async {
        setReduceMotion(tester, on: isReduced);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        journey.deliver(begun());
        await open(tester);
        await tester.pumpAndSettle();
        unawaited(GoRouter.of(tester.element(_tabs)).push('/close'));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(isMoving(tester), !isReduced);
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(isMoving(tester), !isReduced);
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget);
      },
    );
  }

  testWidgets('one clock serves the app and stops with it', (tester) async {
    journey.deliver(begun());
    await open(tester);
    final moment = tester.element(_tabs).read<MomentCubit>();
    leaveAndComeBack(tester);
    await tester.pump();
    expect(tester.element(_tabs).read<MomentCubit>(), same(moment));

    await tester.pumpWidget(const SizedBox());
    expect(moment.isClosed, isTrue);
    expect(plan.listeners, 0);
    expect(journey.listeners, 0);
  });
}
