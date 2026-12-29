import 'dart:math';

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/presentation/cubits/plan_cubit.dart';
import 'package:diya/features/plan/presentation/pages/plan_page.dart';
import 'package:diya/features/plan/presentation/widgets/plan_day_tile.dart';
import 'package:diya/shared/widgets/lamp.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

void main() {
  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late DateTime now;
  late List<int> opened;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository();
    now = DateTime(2027, 1, 1, 10);
    opened = [];
  });

  /// Days 1 to [last] closed on 1 January, each with [unlit] left.
  JourneyProgress upTo(
    int last, {
    Set<int> begunEarly = const {},
    Map<int, Set<String>> unlit = const {},
  }) => begun(
    firstDay: 1,
    logs: {
      for (var day = 1; day <= last; day++)
        day: closedLog(
          day,
          on: 1,
          copy: planDay(day),
          unlit: unlit[day] ?? const {},
        ),
    },
    begunEarly: begunEarly,
  );

  Future<void> atNow(Future<void> Function() run) =>
      withClock(Clock(() => now), run);

  Future<void> build(WidgetTester tester, [JourneyProgress? progress]) =>
      atNow(() async {
        if (progress != null) journey.deliver(progress);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.of(Prahar.todi),
            home: BlocProvider(
              create: (_) => MomentCubit(),
              child: BlocProvider(
                create: (context) => PlanCubit(plan, journey, context.read()),
                child: PlanPage(onOpenDay: opened.add),
              ),
            ),
          ),
        );
      });

  Future<void> open(WidgetTester tester, [JourneyProgress? progress]) async {
    await build(tester, progress);
    await atNow(tester.pumpAndSettle);
  }

  Future<void> moveTo(WidgetTester tester, DateTime time) async {
    now = time;
    await atNow(() async {
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
    });
  }

  Finder tile(int day) => find.byWidgetPredicate(
    (widget) => widget is PlanDayTile && widget.row.number == day,
  );
  Finder inTile(int day, String text) =>
      find.descendant(of: tile(day), matching: find.text(text));
  double offset(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
  String label(WidgetTester tester, int day) =>
      tester.getSemantics(tile(day)).label;

  /// Whether the list is drawn, and not only laid out.
  bool isDrawn(WidgetTester tester) =>
      tile(1).evaluate().isNotEmpty &&
      tester
          .renderObjectList<RenderOpacity>(
            find.ancestor(of: tile(1), matching: find.byType(Opacity)),
          )
          .every((opacity) => opacity.opacity == 1);

  group('what is shown', () {
    testWidgets('is every phase with its days, in order', (tester) async {
      setScreen(tester, const Size(380, 3000));
      await open(tester, begun());
      final parts = [
        find.text('Twenty-three days'),
        find.text('On time. Ends 20 January.'),
        for (final Phase(:title, :from, :to)
            in FakePlanRepository.bundled.phases) ...[
          find.text(title),
          for (var day = from; day <= to; day++) tile(day),
        ],
      ];
      expect(parts, hasLength(2 + 5 + 23));
      final tops = [for (final part in parts) tester.getTopLeft(part).dy];
      expect(tops, [...tops]..sort());
    });

    testWidgets('the heading counts the days of the plan', (tester) async {
      final Plan(:formatVersion, :revision, :phases, :days) =
          FakePlanRepository.bundled;
      plan.deliver(
        Plan(
          formatVersion: formatVersion,
          revision: revision,
          phases: phases.take(2).toList(),
          days: days.take(10).toList(),
        ),
      );
      await open(tester, begun());
      expect(find.text('Ten days'), findsOneWidget);
      expect(tile(10), findsOneWidget);
    });

    testWidgets('the open day stands between two lines', (tester) async {
      await open(tester, begun(firstDay: 8));
      expect(inTile(8, 'Open now'), findsOneWidget);
      expect(find.text('Open now'), findsOneWidget);
      expect(inTile(9, '2 January'), findsOneWidget);
      bool hasLines(int day) => tester
          .widgetList<DecoratedBox>(
            find.descendant(of: tile(day), matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .any((box) => (box.border?.top.width ?? 0) > 0);
      expect(
        [
          for (final day in [7, 8, 9]) hasLines(day),
        ],
        [false, true, false],
      );
    });

    testWidgets('a closed day has a lit lamp', (tester) async {
      await open(tester, begun(firstDay: 8));
      final lit = [
        for (var day = 1; day <= 23; day++)
          tester
              .widget<Lamp>(
                find.descendant(of: tile(day), matching: find.byType(Lamp)),
              )
              .isLit,
      ];
      expect(lit, [for (var day = 1; day <= 23; day++) day < 8]);
    });

    testWidgets('milestones are gold', (tester) async {
      await open(tester, begun());
      final gold = DiyaColors.of(Prahar.todi).gold;
      for (var day = 1; day <= 23; day++) {
        final title = tester.widget<Text>(inTile(day, planDay(day).title));
        expect(
          title.style?.color == gold,
          planDay(day).isMilestone,
          reason: '$day',
        );
      }
    });

    testWidgets('a closed day lists what was left unlit', (tester) async {
      final [_, _, build, _, push] = planDay(8).targets;
      await open(
        tester,
        upTo(
          8,
          unlit: {
            7: {planDay(7).targets.last.id},
            8: {build.id, push.id},
          },
        ),
      );
      expect(inTile(7, 'Left unlit: push to GitHub'), findsOneWidget);
      expect(
        inTile(8, 'Left unlit: build SyncKit, push to GitHub'),
        findsOneWidget,
      );
      expect(find.textContaining('Left unlit'), findsNWidgets(2));
      expect(
        find.descendant(of: tile(6), matching: find.byType(Text)),
        findsNWidgets(2),
      );
    });

    testWidgets('nothing is said to be open while resting', (tester) async {
      await open(tester, upTo(8));
      expect(find.text('Open now'), findsNothing);
      expect(inTile(9, '2 January'), findsOneWidget);
      expect(find.text('Seven days ahead. Ends 16 January.'), findsOneWidget);
    });

    testWidgets('a finished plan says when it ended', (tester) async {
      now = DateTime(2027, 2, 9, 10);
      await open(tester, upTo(23));
      expect(find.text('22 days ahead. Ended 1 January.'), findsOneWidget);
      expect(find.text('Open now'), findsNothing);
    });

    testWidgets('the dates slip at 4 am without a tap', (tester) async {
      now = DateTime(2027, 1, 2, 3, 58);
      await open(tester, begun());
      expect(inTile(9, '6 January'), findsOneWidget);
      await moveTo(tester, DateTime(2027, 1, 2, 4));
      expect(inTile(9, '7 January'), findsOneWidget);
      expect(find.text('One day behind. Ends 21 January.'), findsOneWidget);
    });
  });

  testWidgets('tapping a day opens it', (tester) async {
    await open(tester, begun(firstDay: 8));
    for (final day in [1, 8, 23]) {
      await tester.ensureVisible(tile(day));
      await tester.tap(tile(day));
    }
    expect(opened, [1, 8, 23]);
  });

  group('the current day', () {
    const size = Size(380, 740);

    for (final (name, progress, day) in [
      ('the open one', upTo(11, begunEarly: {12}), 12),
      ('the last closed one while resting', upTo(12), 12),
    ]) {
      testWidgets('is in view from the first frame drawn, $name', (
        tester,
      ) async {
        setScreen(tester, size);
        await build(tester, progress);
        final tops = <double>[];
        for (var i = 0; i < 8; i++) {
          // Registered before the page's own, so it sees what was painted, and
          // not where the page scrolls to right after.
          tester.binding
            ..addPostFrameCallback((_) {
              if (isDrawn(tester)) tops.add(tester.getTopLeft(tile(day)).dy);
            })
            ..scheduleFrame();
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(tops, hasLength(greaterThan(4)));
        expect(tops, everyElement(moreOrLessEquals(300)));
      });
    }

    testWidgets('needs no scrolling near either end', (tester) async {
      setScreen(tester, size);
      await open(tester, begun(firstDay: 1));
      expect(offset(tester), 0);
      await open(tester, upTo(23));
      expect(tile(23).hitTestable(), findsOneWidget);
    });

    testWidgets('is wholly in view on every screen', (tester) async {
      final long = {for (final target in planDay(12).targets) target.id};
      for (final (size, scale) in screens) {
        setScreen(tester, size, textScale: scale);
        await open(tester, upTo(12, unlit: {12: long}));
        final rect = tester.getRect(tile(12));
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$size $scale');
        expect(
          rect.bottom,
          lessThanOrEqualTo(size.height),
          reason: '$size $scale',
        );
      }
    });

    testWidgets('is found again only when it changes', (tester) async {
      setScreen(tester, size);
      await open(tester, upTo(11, begunEarly: {12}));
      await tester.drag(find.byType(Scrollable), const Offset(0, 250));
      await tester.pumpAndSettle();
      final chosen = offset(tester);
      // The day is closed, a night passes in the plan, and a lamp is lit.
      journey.deliver(upTo(12));
      await tester.pumpAndSettle();
      expect(offset(tester), chosen);
      plan.deliver(planWith(planDay(14, title: 'Renamed')));
      await tester.pumpAndSettle();
      expect(offset(tester), chosen);

      await moveTo(tester, DateTime(2027, 1, 2, 4));
      expect(inTile(13, 'Open now'), findsOneWidget);
      expect(tester.getTopLeft(tile(13)).dy, moreOrLessEquals(300));
    });

    group('after the screen or the text changes', () {
      const upright = Size(360, 640);

      for (final day in [9, 12, 16, 20]) {
        testWidgets('is still in sight, Day $day', (tester) async {
          setScreen(tester, upright);
          await open(tester, upTo(day - 1, begunEarly: {day}));
          for (final (size, scale) in [
            (upright.flipped, 1.0),
            (upright, 1.0),
            (upright, 1.3),
            (upright.flipped, 1.3),
            (upright, 1.0),
          ]) {
            setScreen(tester, size, textScale: scale);
            final tops = <double>[];
            for (var i = 0; i < 4; i++) {
              // What was painted, before the page scrolls.
              tester.binding
                ..addPostFrameCallback((_) {
                  if (isDrawn(tester)) {
                    tops.add(tester.getTopLeft(tile(day)).dy);
                  }
                })
                ..scheduleFrame();
              await tester.pump(const Duration(milliseconds: 16));
            }
            final reason = '$size, $scale times';
            expect(tops, isNotEmpty, reason: reason);
            expect(tops.toSet(), hasLength(1), reason: reason);
            final rect = tester.getRect(tile(day));
            expect(
              rect.top,
              moreOrLessEquals(min(300, size.height - rect.height)),
              reason: reason,
            );
          }
        });
      }

      testWidgets('is left alone once scrolled out of sight', (tester) async {
        setScreen(tester, upright);
        await open(tester, upTo(19, begunEarly: {20}));
        tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .jumpTo(150);
        await tester.pumpAndSettle();
        for (final (size, scale) in [
          (upright.flipped, 1.0),
          (upright, 1.0),
          (upright, 1.3),
        ]) {
          setScreen(tester, size, textScale: scale);
          await tester.pumpAndSettle();
          expect(offset(tester), 150, reason: '$size, $scale times');
        }
      });

      testWidgets('keeps the place chosen when nothing changes', (
        tester,
      ) async {
        setScreen(tester, upright);
        await open(tester, upTo(11, begunEarly: {12}));
        await tester.drag(find.byType(Scrollable), const Offset(0, 100));
        await tester.pumpAndSettle();
        final chosen = offset(tester);
        // A keyboard on another tab makes this one lower for a while.
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(offset(tester), chosen);
      });
    });
  });

  group('a screen reader', () {
    testWidgets('hears each day as one button', (tester) async {
      await open(
        tester,
        upTo(
          7,
          begunEarly: {8},
          unlit: {
            7: {planDay(7).targets.last.id},
          },
        ),
      );
      expect(label(tester, 6), 'Day 6. Drift Feed. Closed.');
      expect(
        label(tester, 7),
        'Day 7. Vault. Closed. Left unlit: push to GitHub.',
      );
      expect(label(tester, 8), 'Day 8. SyncKit. Milestone. Open now.');
      expect(label(tester, 9), 'Day 9. Spectrum. Expected 2 January.');
      for (final day in [6, 7, 8, 9]) {
        final node = tester.getSemantics(tile(day));
        expect(node, isSemantics(isButton: true, hasTapAction: true));
        expect(node.childrenCount, 0);
        expect(node.rect.height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('goes from top to bottom, with phases as headings', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 3000));
      await open(tester, begun());
      final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
      expect(nodes.take(4).map((node) => node.label), [
        'Twenty-three days',
        'On time. Ends 20 January.',
        'Visibility',
        'Day 1. Résumé. Closed.',
      ]);
      expect(nodes, hasLength(2 + 5 + 23));
      expect(
        [
          for (final node in nodes)
            if (node.flagsCollection.isHeader) node.label,
        ],
        [
          'Twenty-three days',
          for (final phase in FakePlanRepository.bundled.phases) phase.title,
        ],
      );
    });
  });

  testWidgets('progress that cannot be read says so, and can be tried again', (
    tester,
  ) async {
    journey.fail();
    await open(tester);
    expect(
      find.text('Your progress could not be read. Nothing has been changed.'),
      findsOneWidget,
    );
    journey.deliverToNext(begun());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Twenty-three days'), findsOneWidget);
    journey.fail();
    await tester.pumpAndSettle();
    expect(find.text('Twenty-three days'), findsOneWidget);
  });

  testWidgets('every day fits every screen, with nothing lit', (tester) async {
    final hindi = planDay(
      9,
      title: 'अभ्यास और धैर्य',
      changes: {
        'targets': [
          {
            'id': 'd09-hindi',
            'text': 'हर सवाल का जवाब ज़ोर से बोलकर दो',
            'followsReading': false,
          },
        ],
      },
    );
    final days = [
      for (var day = 1; day <= 23; day++)
        if (day == 9) hindi else planDay(day),
    ];
    final progress = begun(
      firstDay: 1,
      logs: {
        for (final day in days)
          day.number: closedLog(
            day.number,
            on: 1,
            copy: day,
            unlit: {for (final target in day.targets) target.id},
          ),
      },
    );
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      await open(tester, progress);
      await expectReadable(tester, size, reason: '$size, $scale times');
      await open(tester, begun());
      await expectReadable(tester, size, reason: '$size, $scale times');
    }
  });
}
