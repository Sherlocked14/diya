import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_times_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/journey_row.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fake_sitting_repository.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/haptics.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/pump_diya.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

const _failure = 'That could not be saved. Try again.';
const _unreadable =
    'Your progress could not be read. Nothing has been changed.';
const _openPage = 'Open the day’s page';

void main() {
  final day8 = planDay(8);

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeSittingRepository sittings;
  late DateTime now;
  late List<Object> opened;

  setUpAll(loadFonts);
  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository();
    sittings = FakeSittingRepository()..deliver([]);
    now = DateTime(2027, 1, 1, 10);
    opened = [];
  });

  Future<void> open(WidgetTester tester, [JourneyProgress? progress]) async {
    if (progress != null) journey.deliver(progress);
    await withClock(Clock(() => now), () async {
      await tester.pumpWidget(
        BlocProvider(
          create: (_) => MomentCubit(),
          child: MaterialApp(
            theme: AppTheme.of(Prahar.todi),
            home: MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (context) => TodayCubit(
                    plan,
                    journey,
                    BeginNextDay(plan, journey),
                    context.read(),
                  ),
                ),
                BlocProvider(create: (_) => SittingTimesCubit(sittings)),
              ],
              child: TodayPage(
                onOpenDay: (day) => opened.add(('day', day)),
                onOpenVerse: (day) => opened.add(('verse', day)),
                onSit: (day, id) => opened.add(('sit', day, id)),
                onCloseDay: () => opened.add('close'),
                onOpenRecord: () => opened.add('record'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    });
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
    await tester.pump();
  }

  Color? colorOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color;

  group('the open day', () {
    testWidgets('shows its window, targets and verse', (tester) async {
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-build', 'gone'},
          },
        ),
      );
      final window = tester.widget<SkyWindow>(find.byType(SkyWindow));
      expect(window.title, 'SyncKit');
      expect(window.prahar, Prahar.todi);
      expect(window.lamps, [false, false, true, false, false]);
      expect(find.text('Day 8 of 23'), findsOneWidget);
      final row = tester.widget<JourneyRow>(find.byType(JourneyRow));
      expect((row.position, row.total, row.positionClosed), (8, 23, false));
      for (final target in day8.targets) {
        expect(find.text(target.text), findsOneWidget);
      }
      expect(find.text(day8.verse.hindi.first), findsOneWidget);
      expect(find.text(day8.verse.hindi.last), findsNothing);
      expect(find.text(day8.verse.poet.name), findsOneWidget);
    });

    for (final (day, sentence) in [
      (1, 'On time, ends 16 January'),
      (2, 'One day behind, ends 17 January'),
      (20, '19 days behind, ends 4 February'),
    ]) {
      testWidgets('on $day January it says "$sentence"', (tester) async {
        now = DateTime(2027, 1, day, 10);
        await open(tester, begun(firstDay: 8));
        expect(find.text(sentence), findsOneWidget);
        final soft = DiyaColors.of(Prahar.todi).soft;
        expect(colorOf(tester, sentence), soft);
        expect(colorOf(tester, 'Day 8 of 23'), isNot(soft));
      });
    }

    testWidgets('begun early, it says it is ahead', (tester) async {
      await open(
        tester,
        begun(firstDay: 7, logs: {7: closedLog(7, on: 1)}, begunEarly: {8}),
      );
      expect(find.text('One day ahead, ends 16 January'), findsOneWidget);
    });

    testWidgets('its links and its verse lead to their pages', (tester) async {
      await open(tester, begun(firstDay: 8));
      await tap(tester, find.text(_openPage));
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.text(day8.verse.hindi.first));
      await tap(tester, find.text(day8.verse.poet.name));
      expect(opened, [('day', 8), 'close', ('verse', 8), ('verse', 8)]);
    });
  });

  group('a target', () {
    testWidgets('is announced with its state', (tester) async {
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-push'},
          },
        ),
      );
      for (final (text, isLit) in [
        ('Build SyncKit', false),
        ('Push to GitHub', true),
      ]) {
        expect(
          tester.getSemantics(find.text(text)),
          isSemantics(
            label: text,
            isButton: true,
            hasToggledState: true,
            isToggled: isLit,
            hasTapAction: true,
          ),
        );
      }
    });

    testWidgets('is quieter once lit', (tester) async {
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-push'},
          },
        ),
      );
      final colors = DiyaColors.of(Prahar.todi);
      expect(colorOf(tester, 'Push to GitHub'), colors.soft);
      expect(colorOf(tester, 'Build SyncKit'), colors.cream);
    });

    testWidgets('can be tapped anywhere up to the time beside it', (
      tester,
    ) async {
      setScreen(tester, const Size(360, 1200));
      await open(tester, begun(firstDay: 8));
      final row = tester.getSemantics(find.text('Read')).rect.size;
      expect(row.height, greaterThanOrEqualTo(48));
      const end = 360 - 32 - 48 - 8.0;
      expect(row.width, end - 32);
      final text = tester.getRect(find.text('Read'));
      await tester.tapAt(Offset(end - 2, text.center.dy + 22));
      await tester.tapAt(Offset(34, text.center.dy - 22));
      expect(journey.saves, hasLength(2));
    });

    testWidgets('changes only once it is saved', (tester) async {
      await open(tester, begun(firstDay: 8));
      List<bool> lamps() =>
          tester.widget<SkyWindow>(find.byType(SkyWindow)).lamps;
      await tap(tester, find.text('Build SyncKit'));
      expect(journey.saves, [(day: 8, target: 'd08-build', lit: true)]);
      expect(lamps(), everyElement(isFalse));
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-build'},
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(lamps(), [false, false, true, false, false]);
    });

    testWidgets('gives a light haptic tap only when the owner lights it', (
      tester,
    ) async {
      final taps = recordHaptics(tester);
      await open(tester, begun(firstDay: 8));
      await tap(tester, find.text('Build SyncKit'));
      expect(taps, [light]);
      await tap(tester, find.text('Build SyncKit'));
      expect(taps, hasLength(1));
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-push'},
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(taps, hasLength(1));
      await tap(tester, find.text('Push to GitHub'));
      expect(taps, hasLength(1));
      await tap(tester, find.text('Read'));
      expect(taps, hasLength(2));
    });
  });

  group('sitting with a lamp', () {
    final ten = DateTime(2027, 1, 1, 10);
    final build = day8.targets.singleWhere(
      (target) => target.id == 'd08-build',
    );

    testWidgets('each row says Sit, what is left, or the time', (tester) async {
      now = ten.add(const Duration(hours: 2));
      sittings.deliver([
        sittingAt(ten),
        sittingAt(ten.add(const Duration(minutes: 50)), stopped: 35),
        sittingAt(
          ten.add(const Duration(minutes: 101)),
          targetId: 'd08-practise',
        ),
      ]);
      await open(tester, begun(firstDay: 8));
      expect(find.text('1 h 20 min'), findsOneWidget);
      expect(find.text('26 min left'), findsOneWidget);
      expect(find.text('Sit'), findsNWidgets(day8.targets.length - 2));

      // The minutes go down by themselves.
      now = now.add(const Duration(minutes: 1));
      await withClock(
        Clock(() => now),
        () => tester.pump(const Duration(minutes: 1)),
      );
      await tester.pump();
      expect(find.text('25 min left'), findsOneWidget);
    });

    testWidgets('is a button of its own beside the lamp', (tester) async {
      await open(tester, begun(firstDay: 8));
      final row = find.byKey(ValueKey(build.id));
      Finder button(String text) => find.ancestor(
        of: find.descendant(of: row, matching: find.text(text)),
        matching: find.byType(Pressable),
      );
      final lamp = button(build.text);
      final sit = button('Sit');
      final Size(:width, :height) = tester.getSize(sit);
      expect(width, greaterThanOrEqualTo(48));
      expect(height, greaterThanOrEqualTo(48));
      expect(
        tester.getTopLeft(sit).dx - tester.getTopRight(lamp).dx,
        greaterThanOrEqualTo(8),
      );

      await tap(tester, sit);
      expect(opened, [('sit', 8, 'd08-build')]);
      expect(journey.saves, isEmpty);
      await tap(tester, lamp);
      expect(opened, hasLength(1));
      expect(journey.saves, hasLength(1));
    });

    testWidgets('a screen reader hears both', (tester) async {
      now = ten.add(const Duration(minutes: 19));
      sittings.deliver([
        sittingAt(ten),
        sittingAt(ten, targetId: 'd08-practise', stopped: 5),
      ]);
      await open(tester, begun(firstDay: 8));
      for (final label in [
        build.text,
        '${build.text}, 26 minutes left',
        'Practise the syntax, 5 minutes kept',
        'Sit with ${day8.targets.last.text}',
      ]) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.flagsCollection.isButton, isTrue, reason: label);
      }
    });

    testWidgets('sittings that cannot be read keep nothing back', (
      tester,
    ) async {
      sittings.fail();
      await open(tester, begun(firstDay: 8));
      expect(find.text('Sit'), findsNWidgets(day8.targets.length));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the time leaves most of the row to the lamp', (tester) async {
      now = ten;
      sittings.deliver([
        for (final target in day8.targets)
          sittingAt(
            ten,
            targetId: target.id,
            minutes: 90,
            stopped: target == build ? null : 80,
          ),
      ]);
      for (final (size, scale) in screens) {
        final why = '$size at $scale';
        setScreen(tester, size, textScale: scale);
        await tester.pumpWidget(const SizedBox());
        await open(tester, begun(firstDay: 8));
        await expectReadable(tester, size, reason: why);
        final row = find.byKey(ValueKey(build.id));
        final time = find.ancestor(
          of: find.descendant(of: row, matching: find.text('1 h 30 min left')),
          matching: find.byType(Pressable),
        );
        expect(
          tester.getSize(time).width,
          lessThan(tester.getSize(row).width / 2),
          reason: why,
        );
      }
    });
  });

  group('the last lamp', () {
    const others = {'d08-practise', 'd08-build', 'd08-answer', 'd08-push'};

    testWidgets('feels finished, and not light as well', (tester) async {
      final felt = recordHaptics(tester);
      await open(tester, begun(firstDay: 8, lit: {8: others}));
      await tap(tester, find.text('Read'));
      expect(felt, [finished]);
      await tap(tester, find.text('Read'));
      expect(felt, hasLength(1));
    });

    testWidgets('counts the taps that are still being saved', (tester) async {
      final felt = recordHaptics(tester);
      journey.onSave = () => Completer<void>().future;
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: others.difference({'d08-push'}),
          },
        ),
      );
      await tap(tester, find.text('Read'));
      await tap(tester, find.text('Push to GitHub'));
      expect(felt, [light, finished]);
      // Out again, and then it is not the last one that is lit.
      await tap(tester, find.text('Read'));
      await tap(tester, find.text('Build SyncKit'));
      await tap(tester, find.text('Build SyncKit'));
      expect(felt, [light, finished, light]);
    });
  });

  testWidgets('each failed save is felt, also when the message stays', (
    tester,
  ) async {
    final felt = recordHaptics(tester);
    journey.onSave = () async => throw Exception('disk full');
    await open(tester, begun(firstDay: 8));
    await tap(tester, find.text('Read'));
    expect(felt, [light, refused]);
    await tap(tester, find.text('Read'));
    expect(felt, [light, refused, light, refused]);
    await tester.pump(const Duration(minutes: 1));
    expect(felt, hasLength(4));
  });

  testWidgets('a failed save is told until one works', (tester) async {
    setScreen(tester, const Size(360, 640));
    journey.onSave = () async => throw Exception('disk full');
    await open(tester, begun(firstDay: 8));
    expect(find.text(_failure), findsNothing);
    await tester.ensureVisible(find.text('Read'));
    await tester.pump();
    final before = tester.getRect(find.text('Read'));
    await tester.tap(find.text('Read'));
    await tester.pump();
    await tester.pump();

    expect(
      tester.getSemantics(find.text(_failure)),
      isSemantics(label: _failure, isLiveRegion: true),
    );
    // In sight wherever the page is scrolled, and nothing jumps.
    expect(tester.getRect(find.text(_failure)).bottom, lessThanOrEqualTo(640));
    expect(find.text(_failure).hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Read')), before);

    journey.onSave = () async {};
    await tap(tester, find.text('Read'));
    expect(find.text(_failure), findsNothing);
  });

  group('time passing', () {
    testWidgets('a closed day gives way to the next at 4 am', (tester) async {
      now = DateTime(2027, 1, 2, 3, 59);
      await open(
        tester,
        begun(firstDay: 8, logs: {8: closedLog(8, on: 1, copy: day8)}),
      );
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      now = DateTime(2027, 1, 2, 4);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text('Day 9 of 23'), findsOneWidget);
      expect(find.text('On time, ends 16 January'), findsOneWidget);
    });

    testWidgets('the window follows the hour', (tester) async {
      final felt = recordHaptics(tester);
      now = DateTime(2027, 1, 1, 11, 59);
      await open(tester, begun(firstDay: 8));
      expect(find.text(Prahar.todi.caption), findsOneWidget);
      now = DateTime(2027, 1, 1, 12);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text(Prahar.sarang.caption), findsOneWidget);
      await tester.pumpAndSettle();
      expect(felt, isEmpty);
    });
  });

  group('a closed day', () {
    for (final (name, day) in [('resting', 8), ('complete', 23)]) {
      testWidgets('when $name shows its saved title and verse', (tester) async {
        final copy = planDay(day, title: 'As it was');
        await open(
          tester,
          begun(
            firstDay: day,
            logs: {day: closedLog(day, on: 1, copy: copy)},
          ),
        );
        expect(find.text('As it was is closed.'), findsOneWidget);
        final row = tester.widget<JourneyRow>(find.byType(JourneyRow));
        expect((row.position, row.total, row.positionClosed), (day, 23, true));
        final verse = tester.widget<VerseView>(find.byType(VerseView)).verse;
        expect(verse, copy.verse);
      });
    }
  });

  group('resting', () {
    const orRest = 'Or rest. It opens by itself in the morning.';
    final begin = find.text('Begin Spectrum now');
    final resting = begun(
      firstDay: 8,
      logs: {8: closedLog(8, on: 1, copy: day8)},
    );

    Future<void> press(WidgetTester tester, Finder finder) =>
        withClock(Clock(() => now), () => tap(tester, finder));

    bool isEnabled(WidgetTester tester) =>
        tester.widget<DiyaButton>(find.byType(DiyaButton)).onPressed != null;

    testWidgets('offers the next day, or rest', (tester) async {
      setScreen(tester, const Size(360, 1000));
      await open(tester, resting);
      final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
      final verse = day8.verse;
      expect(nodes.map((node) => node.label), [
        'SyncKit is closed.',
        '8 of 23 days closed',
        ...verse.urdu,
        ...verse.hindi,
        verse.meaning,
        verse.poet.name,
        '${verse.poet.years}. ${verse.poet.note}',
        'Begin Spectrum now',
        orRest,
      ]);
      expect(
        nodes[nodes.length - 2],
        isSemantics(isButton: true, hasTapAction: true),
      );
    });

    testWidgets('begins the next day once, when it is saved', (tester) async {
      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await open(tester, resting);
      await press(tester, begin);
      expect(isEnabled(tester), isFalse);
      await press(tester, begin);
      expect(journey.saves, [(begun: 9)]);
      saving.complete();
      await tester.pump();
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      journey.deliver(begun(firstDay: 8, logs: resting.logs, begunEarly: {9}));
      await tester.pumpAndSettle();
      expect(find.text('Day 9 of 23'), findsOneWidget);

      // Day 8 again, reopened and closed.
      journey.deliver(resting);
      await tester.pumpAndSettle();
      expect(isEnabled(tester), isTrue);
    });

    testWidgets('says when beginning fails, and stays', (tester) async {
      final felt = recordHaptics(tester);
      setScreen(tester, const Size(360, 640));
      journey.onSave = () async => throw Exception('disk full');
      await open(tester, resting);
      expect(find.text(_failure), findsNothing);
      await press(tester, begin);
      expect(
        tester.getSemantics(find.text(_failure)),
        isSemantics(label: _failure, isLiveRegion: true),
      );
      expect(find.text(_failure).hitTestable(), findsOneWidget);
      expect(felt, [refused]);
      expect(find.text('SyncKit is closed.'), findsOneWidget);
      expect(isEnabled(tester), isTrue);

      final saving = Completer<void>();
      journey.onSave = () => saving.future;
      await press(tester, begin);
      expect(find.text(_failure), findsNothing);
      saving.complete();
      await tester.pump();
      expect(journey.saves, hasLength(2));
    });

    testWidgets('forgets a failure once the next day is open', (tester) async {
      journey.onSave = () async => throw Exception('disk full');
      await open(tester, resting);
      await press(tester, begin);
      expect(find.text(_failure), findsOneWidget);
      now = DateTime(2027, 1, 2, 4);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text('Day 9 of 23'), findsOneWidget);
      journey.deliver(
        begun(firstDay: 8, logs: {...resting.logs, 9: closedLog(9, on: 2)}),
      );
      await tester.pumpAndSettle();
      expect(find.text('Spectrum is closed.'), findsOneWidget);
      expect(find.text(_failure), findsNothing);
    });

    testWidgets('a tap just after 4 am opens the day that has come', (
      tester,
    ) async {
      now = DateTime(2027, 1, 2, 3, 59, 50);
      await open(tester, resting);
      // Before the minute that would have changed the page.
      now = DateTime(2027, 1, 2, 4, 0, 5);
      await press(tester, begin);
      expect(journey.saves, isEmpty);
      expect(find.text('Day 9 of 23'), findsOneWidget);
    });

    testWidgets('once finished it leads to the record', (tester) async {
      await open(tester, begun(firstDay: 23, logs: {23: closedLog(23, on: 1)}));
      expect(find.text('Homecoming is closed.'), findsOneWidget);
      expect(find.text(orRest), findsNothing);
      await tap(tester, find.text('See the whole record'));
      expect(opened, ['record']);
    });

    testWidgets('fits every screen after every day', (tester) async {
      journey.onSave = () async => throw Exception('disk full');
      for (final (size, scale) in screens) {
        setScreen(tester, size, textScale: scale);
        // Before the longest titles, the longest verse, and at the end.
        for (final day in [2, 12, 15, 20, 23]) {
          await tester.pumpWidget(const SizedBox());
          await open(
            tester,
            begun(firstDay: day, logs: {day: closedLog(day, on: 1)}),
          );
          if (day < 23) await press(tester, find.byType(DiyaButton));
          final reason = 'day $day at $size, $scale times';
          await expectReadable(tester, size, reason: reason);
          await tester.ensureVisible(find.byType(DiyaButton));
          await tester.pump();
          final button = tester.getRect(find.byType(DiyaButton));
          expect(button.bottom, lessThanOrEqualTo(size.height), reason: reason);
        }
      }
    });
  });

  group('progress that cannot be read', () {
    testWidgets('says so and can be tried again', (tester) async {
      journey.fail();
      await open(tester);
      expect(find.text(_unreadable), findsOneWidget);
      journey.deliverToNext(begun(firstDay: 8));
      await tap(tester, find.text('Try again'));
      expect(find.text(_unreadable), findsNothing);
      expect(find.text('Day 8 of 23'), findsOneWidget);
    });

    testWidgets('keeps what is shown once something is', (tester) async {
      await open(tester, begun(firstDay: 8));
      journey.fail();
      await tester.pump();
      await tester.pump();
      expect(find.text(_unreadable), findsNothing);
      expect(find.text('Day 8 of 23'), findsOneWidget);
    });
  });

  testWidgets('a screen reader goes from top to bottom', (tester) async {
    setScreen(tester, const Size(360, 1400));
    now = DateTime(2027, 1, 2, 10);
    journey.onSave = () async => throw Exception('disk full');
    await open(tester, begun(firstDay: 8));
    await tap(tester, find.text('Read'));
    final nodes = tester.semantics.simulatedAccessibilityTraversal();
    expect(nodes.map((node) => node.label), [
      'SyncKit\n${Prahar.todi.caption}',
      'Day 8 of 23',
      'One day behind, ends 17 January',
      '7 of 23 days closed',
      for (final target in day8.targets) ...[
        target.text,
        'Sit with ${target.text}',
      ],
      _openPage,
      'Close the day',
      '${day8.verse.hindi.first}\n${day8.verse.poet.name}',
      _failure,
    ]);
    expect(nodes.first, isSemantics(isHeader: true));
    for (final node in nodes.skip(14).take(3)) {
      expect(node, isSemantics(isButton: true, hasTapAction: true));
    }
  });

  for (final isReduced in [true, false]) {
    testWidgets('a lamp ${isReduced ? 'lights at once' : 'catches fire'} when '
        'motion ${isReduced ? 'is' : 'is not'} reduced', (tester) async {
      setReduceMotion(tester, on: isReduced);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await open(tester, begun(firstDay: 8));
      now = DateTime(2027, 1, 1, 12);
      await tester.pump(const Duration(minutes: 1));
      await tap(tester, find.text('Build SyncKit'));
      journey.deliver(
        begun(
          firstDay: 8,
          lit: {
            8: {'d08-build'},
          },
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(isMoving(tester), !isReduced);
      await tester.pumpAndSettle();
    });
  }

  group('with the longest texts of the plan', () {
    T longest<T>(Iterable<T> all, String Function(T) text) =>
        all.reduce((a, b) => text(b).length > text(a).length ? b : a);

    final days = FakePlanRepository.bundled.days;
    final title = longest(days, (day) => day.title).title;
    final target = longest([
      for (final day in days) ...day.targets,
    ], (target) => target.text).text;
    final hindi = longest(days, (day) => day.verse.hindi.first).verse.hindi;
    final poet = longest(days, (day) => day.verse.poet.name).verse.poet.name;

    /// Day 8 with every text as long as it gets.
    PlanDay longDay() => PlanDay(
      number: 8,
      title: title,
      subtitle: day8.subtitle,
      isMilestone: true,
      reading: day8.reading,
      practice: day8.practice,
      make: day8.make,
      questions: day8.questions,
      targets: [
        for (final PlanTarget(:id, :followsReading) in day8.targets)
          PlanTarget(id: id, text: target, followsReading: followsReading),
      ],
      verse: Verse(
        hindi: hindi,
        urdu: const [],
        meaning: day8.verse.meaning,
        poet: Poet(name: poet, years: '', note: ''),
      ),
    );

    for (final (size, scale) in [
      for (final width in [320.0, 360.0, 380.0, 411.0])
        for (final scale in [1.0, 1.3, 2.0]) (Size(width, 640), scale),
      (const Size(800, 360), 1.0),
      (const Size(800, 360), 2.0),
    ]) {
      testWidgets(
        'all of it fits ${size.width} by ${size.height} at $scale times text',
        (tester) async {
          setScreen(tester, size, textScale: scale);
          plan.deliver(planWith(longDay()));
          now = DateTime(2027, 1, 19, 10);
          journey.onSave = () async => throw Exception('disk full');
          await open(tester, begun(firstDay: 8));
          await tap(tester, find.text(target).first);
          expect(find.text(_failure), findsOneWidget);
          expect(tester.takeException(), isNull);

          final texts = find.byType(Text);
          for (var i = 0; i < texts.evaluate().length; i++) {
            final text = texts.at(i);
            await tester.ensureVisible(text);
            await tester.pump();
            final rect = tester.getRect(text);
            final reason = tester.widget<Text>(text).data;
            expect(rect.left, greaterThanOrEqualTo(0), reason: reason);
            expect(rect.right, lessThanOrEqualTo(size.width), reason: reason);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: reason);
            // A narrower box than the longest word would cut it in two.
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            expect(
              paragraph.getMinIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.01),
              reason: reason,
            );
          }
          await tap(tester, find.text(poet));
          expect(opened, [('verse', 8)]);
        },
      );
    }
  });

  for (final width in [800.0, 1200.0]) {
    testWidgets('content is 480 wide and centred, $width wide', (tester) async {
      setScreen(tester, Size(width, 400));
      await open(tester, begun(firstDay: 8));
      final window = tester.getRect(find.byType(SkyWindow));
      expect(window.width, 480);
      expect(window.center.dx, width / 2);
      for (final target in day8.targets) {
        final row = tester.getSemantics(find.text(target.text)).rect;
        // Beside it are the gap and "Sit".
        expect(row.width, 480 - 64 - 8 - 48);
      }

      // The empty sides scroll too, for a thumb at the edge.
      await tester.dragFrom(const Offset(20, 300), const Offset(0, -100));
      await tester.pump();
      expect(tester.getRect(find.byType(SkyWindow)).top, lessThan(0));

      journey.deliver(
        begun(firstDay: 8, logs: {8: closedLog(8, on: 1, copy: day8)}),
      );
      await tester.pumpAndSettle();
      final verse = tester.getRect(find.byType(VerseView));
      expect(verse.width, lessThanOrEqualTo(480));
      expect(verse.center.dx, width / 2);
    });
  }

  testWidgets('it stays clear of the system bars', (tester) async {
    setScreen(tester, const Size(360, 640));
    tester.view.padding = const FakeViewPadding(top: 40);
    await open(tester, begun(firstDay: 8));
    expect(
      tester.getRect(find.byType(SkyWindow)).top,
      greaterThanOrEqualTo(40),
    );
  });

  group('a new plan for the open day', () {
    /// Day 8 with only these of its targets, in this order.
    void deliverTargets(List<PlanTarget> targets) => plan.deliver(
      planWith(
        planDay(
          8,
          changes: {
            'targets': [
              for (final PlanTarget(:id, :text, :followsReading) in targets)
                {'id': id, 'text': text, 'followsReading': followsReading},
            ],
          },
        ),
      ),
    );

    testWidgets('moves its lamps without lighting them again', (tester) async {
      final last = day8.targets.last;
      await open(
        tester,
        begun(
          firstDay: 8,
          lit: {
            8: {last.id},
          },
        ),
      );
      await tester.pumpAndSettle();
      deliverTargets(day8.targets.reversed.toList());
      await tester.pump();
      await tester.pump();
      expect(tester.widget<SkyWindow>(find.byType(SkyWindow)).lamps, [
        true,
        ...List.filled(day8.targets.length - 1, false),
      ]);
      expect(isMoving(tester), isFalse);
    });

    testWidgets('that takes a lamp away while flames grow leaves nothing '
        'running', (tester) async {
      final [_, practise, build, _, push] = day8.targets;
      JourneyProgress lit(Set<String> ids) => begun(firstDay: 8, lit: {8: ids});
      await open(tester, lit({push.id}));
      journey.deliver(lit({push.id, practise.id}));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(isMoving(tester), isTrue);
      deliverTargets([practise, build, push]);
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.widget<SkyWindow>(find.byType(SkyWindow)).lamps, [
        true,
        false,
        true,
      ]);
      expect(isMoving(tester), isFalse);
    });

    testWidgets('takes away the message about a target that has gone', (
      tester,
    ) async {
      final [kept, gone, ...] = day8.targets.reversed.toList();
      journey.onSave = () async => throw Exception('disk full');
      await open(tester, begun(firstDay: 8));
      await tap(tester, find.text(gone.text));
      expect(find.text(_failure), findsOneWidget);
      deliverTargets([kept]);
      await tester.pumpAndSettle();
      expect(find.text(gone.text), findsNothing);
      expect(find.text(_failure), findsNothing);
    });
  });

  testWidgets('the lamps of the next day are not newly lit', (tester) async {
    await open(tester, begun(firstDay: 8));
    journey.deliver(
      begun(
        firstDay: 8,
        logs: {8: closedLog(8, on: 1, copy: day8)},
        begunEarly: {9},
        lit: {
          9: {planDay(9).targets.last.id},
        },
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Spectrum'), findsOneWidget);
    expect(tester.widget<SkyWindow>(find.byType(SkyWindow)).lamps.last, isTrue);
    expect(isMoving(tester), isFalse);
  });

  testWidgets('leaving Today lets go of the journey', (tester) async {
    await open(tester, begun(firstDay: 8));
    final saving = Completer<void>();
    journey.onSave = () => saving.future;
    await tap(tester, find.text('Read'));
    await tester.pumpWidget(const SizedBox());
    saving.completeError(Exception('disk full'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(max(journey.listeners, plan.listeners), 0);
  });
}
