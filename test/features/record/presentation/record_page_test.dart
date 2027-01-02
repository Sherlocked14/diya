import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/presentation/cubits/backup_cubit.dart';
import 'package:diya/features/record/presentation/cubits/record_cubit.dart';
import 'package:diya/features/record/presentation/pages/record_page.dart';
import 'package:diya/features/record/presentation/widgets/diary_entry_tile.dart';
import 'package:diya/features/record/presentation/widgets/hours_chart.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/backup.dart';
import '../../../helpers/fake_repositories.dart';
import '../../../helpers/fonts.dart';
import '../../../helpers/plan_days.dart';
import '../../../helpers/reading.dart';
import '../../../helpers/screen.dart';

void main() {
  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late FakeBackupRepository backups;
  late FakeBackupExchange exchange;
  late List<Backup> restored;
  late List<int> opened;
  late DateTime now;

  final question = find.text('Replace everything?');
  final yes = find.text('Replace everything');
  final no = find.text('Keep what I have');

  const pond = Key('pond');

  setUpAll(loadFonts);

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository();
    backups = FakeBackupRepository();
    exchange = FakeBackupExchange()
      ..onPick = () async => File('/cache/file_picker/a.json');
    restored = [];
    opened = [];
    now = DateTime(2027, 1, 3, 20);
  });

  Future<void> atNow(Future<void> Function() run) =>
      withClock(Clock(() => now), run);

  /// With [pages], the page is the second of two that lie side by side.
  Future<void> open(
    WidgetTester tester, [
    JourneyProgress? progress,
    PageController? pages,
  ]) => atNow(() async {
    final page = RecordPage(
      pond: const SizedBox(key: pond, height: 40),
      onOpenVerse: opened.add,
    );
    if (progress != null) journey.deliver(progress);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => MomentCubit(),
        child: MaterialApp(
          theme: AppTheme.of(Prahar.todi),
          home: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (context) => RecordCubit(plan, journey, context.read()),
              ),
              BlocProvider(
                create: (_) =>
                    BackupCubit(backups, exchange, onRestore: restored.add),
              ),
            ],
            child: pages == null
                ? page
                : PageView(
                    controller: pages,
                    allowImplicitScrolling: true,
                    children: [const SizedBox(), page],
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await atNow(tester.pumpAndSettle);
  }

  /// Day 4 with 9 hours and day 5 with 8, begun on 1 January.
  JourneyProgress two() => begun(
    logs: {
      4: closedLog(4, on: 1, copy: planDay(4), hours: 9, line: 'It works.'),
      5: closedLog(5, on: 2, copy: planDay(5)),
    },
  );

  JourneyProgress all({int firstDay = 1, String line = ''}) => begun(
    firstDay: firstDay,
    logs: {
      for (var day = firstDay; day <= 23; day++)
        day: closedLog(day, on: day, copy: planDay(day), line: line),
    },
  );

  bool isEnabled(WidgetTester tester, String label) =>
      tester
          .widget<Pressable>(
            find.ancestor(
              of: find.text(label),
              matching: find.byType(Pressable),
            ),
          )
          .onPressed !=
      null;

  group('the totals', () {
    testWidgets('the pond lies above the hours, and is there before the first '
        'day is closed', (tester) async {
      await open(tester, begun());
      expect(find.byKey(pond), findsOneWidget);
      await open(tester, two());
      expect(
        tester.getRect(find.byKey(pond)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(HoursChart)).top),
      );
    });

    testWidgets('totals leave out days finished before the app', (
      tester,
    ) async {
      await open(tester, two());
      expect(find.text('17 hours so far'), findsOneWidget);
      expect(find.text('2 days closed. On time.'), findsOneWidget);
    });

    testWidgets('leave out a day that was opened again', (tester) async {
      now = DateTime(2027, 1, 4, 20);
      await open(
        tester,
        begun(logs: {...two().logs, 6: reopenedLog(6, hours: 12)}),
      );
      expect(find.text('17 hours so far'), findsOneWidget);
      expect(find.text('2 days closed. One day behind.'), findsOneWidget);
      expect(find.byType(DiaryEntryTile), findsNWidgets(2));
    });

    testWidgets('have singular forms', (tester) async {
      await open(
        tester,
        begun(logs: {4: closedLog(4, on: 3, copy: planDay(4), hours: 1)}),
      );
      expect(find.text('1 hour so far'), findsOneWidget);
      expect(find.text('1 day closed. Two days behind.'), findsOneWidget);
      expect(find.text('1 hour'), findsOneWidget);
    });

    testWidgets('say so when nothing is closed yet', (tester) async {
      await open(tester, begun());
      expect(find.text('No hours yet'), findsOneWidget);
      expect(
        find.text(
          'Each day you close adds its hours and its line to this page.',
        ),
        findsOneWidget,
      );
      expect(find.text('Export a backup'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
    });

    testWidgets('end with the plan', (tester) async {
      now = DateTime(2027, 3, 1, 20);
      await open(tester, all());
      expect(find.text('184 hours in all'), findsOneWidget);
      expect(find.text('23 days closed. Finished on time.'), findsOneWidget);
      await open(tester, begun(logs: all(firstDay: 4).logs));
      expect(find.text('160 hours in all'), findsOneWidget);
      expect(
        find.text('20 days closed. Finished three days behind.'),
        findsOneWidget,
      );
    });

    testWidgets('follow changes and the date without a tap', (tester) async {
      now = DateTime(2027, 1, 4, 3, 58);
      await open(tester, two());
      expect(find.text('2 days closed. On time.'), findsOneWidget);
      now = DateTime(2027, 1, 4, 4);
      await atNow(() async {
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
      });
      expect(find.text('2 days closed. One day behind.'), findsOneWidget);
      journey.deliver(begun(logs: {4: two().logs[4]!}));
      await tester.pumpAndSettle();
      expect(find.text('9 hours so far'), findsOneWidget);
    });
  });

  testWidgets('the chart has the closed days, and is not there before one', (
    tester,
  ) async {
    await open(tester, begun());
    expect(find.byType(HoursChart), findsNothing);
    await open(
      tester,
      begun(logs: {...two().logs, 6: reopenedLog(6, hours: 12)}),
    );
    final chart = tester.widget<HoursChart>(find.byType(HoursChart));
    expect(chart.hours, {4: 9, 5: 8});
    expect(chart.totalDays, 23);
  });

  group('the diary', () {
    testWidgets('is newest first, with the lines', (tester) async {
      await open(tester, two());
      final tiles = tester.widgetList<DiaryEntryTile>(
        find.byType(DiaryEntryTile),
      );
      expect(tiles.map((tile) => tile.entry.day), [5, 4]);
      expect(find.text('It works.'), findsOneWidget);
      // Without a line there are only the title and the hours.
      expect(
        find.descendant(
          of: find.byType(DiaryEntryTile).first,
          matching: find.byType(Text),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('opens the verse of a day', (tester) async {
      await open(tester, two());
      await tap(tester, find.text(planDay(4).title));
      await tap(tester, find.text(planDay(5).title));
      expect(opened, [4, 5]);
    });
  });

  group('exporting', () {
    testWidgets('says nothing when it went well or was cancelled', (
      tester,
    ) async {
      await open(tester, two());
      final texts = find.byType(Text).evaluate().length;
      await tap(tester, find.text('Export a backup'));
      expect(exchange.shared, hasLength(1));
      expect(find.byType(Text), findsNWidgets(texts));
    });

    testWidgets('cannot be tapped twice', (tester) async {
      final made = Completer<Result<File>>();
      backups.onExport = () => made.future;
      await open(tester, two());
      await tester.ensureVisible(find.text('Export a backup'));
      await tester.tap(find.text('Export a backup'));
      await tester.tap(find.text('Export a backup'));
      await tester.tap(find.text('Restore'));
      await tester.pump();
      expect(isEnabled(tester, 'Export a backup'), isFalse);
      expect(isEnabled(tester, 'Restore'), isFalse);
      expect((backups.exports, exchange.picks), (1, 0));
      made.complete(const Err('No room.'));
      await tester.pumpAndSettle();
      expect(isEnabled(tester, 'Restore'), isTrue);
    });

    testWidgets('a failure is in sight and read out', (tester) async {
      backups.onExport = () async => const Err('No room.');
      setScreen(tester, const Size(360, 640));
      await open(tester, all(line: 'A line'));
      await tap(tester, find.text('Export a backup'));
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('No room.').hitTestable(), findsOneWidget);
      expect(
        tester.getSemantics(find.text('No room.')),
        isSemantics(isLiveRegion: true),
      );
    });

    testWidgets('a failure scrolls its own page and nothing around it', (
      tester,
    ) async {
      final made = Completer<Result<File>>();
      backups.onExport = () => made.future;
      final pages = PageController(initialPage: 1);
      addTearDown(pages.dispose);
      setScreen(tester, const Size(360, 640));
      await open(tester, all(line: 'A line'), pages);
      await tester.ensureVisible(find.text('Export a backup'));
      await tester.tap(find.text('Export a backup'));
      await tester.pump();

      pages.jumpToPage(0);
      await tester.pumpAndSettle();
      made.complete(const Err('No room.'));
      await tester.pumpAndSettle();
      expect(pages.page, 0);

      pages.jumpToPage(1);
      await tester.pumpAndSettle();
      expect(find.text('No room.').hitTestable(), findsOneWidget);
    });
  });

  group('restoring', () {
    testWidgets('restore asks before replacing anything', (tester) async {
      await open(tester, two());
      await tap(tester, find.text('Restore'));
      expect(question, findsOneWidget);
      expect(
        find.text(
          'This backup was made on 10 January 2027. '
          'It has 2 closed days and 17 hours.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Everything on this phone now will be replaced. '
          'It cannot be brought back.',
        ),
        findsOneWidget,
      );
      expect(restored, isEmpty);
      await tap(tester, yes);
      expect(question, findsNothing);
      expect(restored, hasLength(1));
      expect(isEnabled(tester, 'Restore'), isFalse);
    });

    for (final (backup, text) in [
      (backupOf(daysClosed: 1, hours: 1), 'It has 1 closed day and 1 hour.'),
      (backupOf(daysClosed: 0, hours: 0), 'It has no closed days yet.'),
    ]) {
      testWidgets('the question says "$text"', (tester) async {
        backups.onCheck = () async => Ok(backup);
        await open(tester, two());
        await tap(tester, find.text('Restore'));
        expect(find.textContaining(text), findsOneWidget);
      });
    }

    testWidgets('every other way out of the question keeps everything', (
      tester,
    ) async {
      await open(tester, two());
      for (final leave in <Future<void> Function()>[
        () => tester.tap(no),
        () => tester.tapAt(const Offset(4, 4)),
        () => tester.binding.handlePopRoute(),
      ]) {
        await tap(tester, find.text('Restore'));
        expect(question, findsOneWidget);
        await leave();
        await tester.pumpAndSettle();
        expect(question, findsNothing);
        expect(isEnabled(tester, 'Restore'), isTrue);
      }
      expect(restored, isEmpty);
    });

    testWidgets('keeping is the button that stands out', (tester) async {
      await open(tester, two());
      await tap(tester, find.text('Restore'));
      expect(
        find.descendant(of: find.byType(DiyaButton), matching: no),
        findsOneWidget,
      );
      expect(tester.getTopLeft(no).dy, lessThan(tester.getTopLeft(yes).dy));
    });

    testWidgets('a double tap answers once', (tester) async {
      await open(tester, two());
      await tap(tester, find.text('Restore'));
      await tester.tap(yes);
      await tester.tap(yes, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(restored, hasLength(1));
      expect(find.byType(RecordPage), findsOneWidget);
    });

    testWidgets('cancelling the file picker does nothing', (tester) async {
      exchange.onPick = () async => null;
      await open(tester, two());
      final texts = find.byType(Text).evaluate().length;
      await tap(tester, find.text('Restore'));
      expect(question, findsNothing);
      expect(find.byType(Text), findsNWidgets(texts));
      expect(isEnabled(tester, 'Restore'), isTrue);
    });

    testWidgets('a refused file says why, until the next try', (tester) async {
      backups.onCheck = () async => const Err('Damaged.');
      await open(tester, two());
      await tap(tester, find.text('Restore'));
      expect(find.text('Damaged.'), findsOneWidget);
      exchange.onPick = () async => null;
      await tap(tester, find.text('Restore'));
      expect(find.text('Damaged.'), findsNothing);
    });

    testWidgets('after a refusal the way to try again is still in sight', (
      tester,
    ) async {
      backups.onCheck = () async => const Err('Damaged.');
      for (final (size, scale) in screens) {
        setScreen(tester, size, textScale: scale);
        await open(tester, all(line: 'A line'));
        await tap(tester, find.text('Restore'));
        for (final text in ['Restore', 'Damaged.']) {
          expect(
            find.text(text).hitTestable(),
            findsOneWidget,
            reason: '$text, $size, $scale times',
          );
        }
      }
    });

    testWidgets('the question does not move when motion is reduced', (
      tester,
    ) async {
      setScreen(tester, const Size(380, 740), reduceMotion: true);
      await open(tester, two());
      await tester.ensureVisible(find.text('Restore'));
      await tester.tap(find.text('Restore'));
      await tester.pump();
      await tester.pump();
      expect(question.hitTestable(), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('a screen reader', () {
    testWidgets('hears each day as one button, in order', (tester) async {
      setScreen(tester, const Size(380, 1600));
      await open(tester, two());
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect(
        nodes.map((node) => node.label).where((label) => label.isNotEmpty),
        [
          '17 hours so far',
          '2 days closed. On time.',
          'Hours of each closed day, from 8 to 9.',
          'Day 5. ${planDay(5).title}. 8 hours.',
          'Day 4. ${planDay(4).title}. 9 hours. It works.',
          'Export a backup',
          'Restore',
        ],
      );
      expect(nodes.first, isSemantics(isHeader: true));
      expect(
        tester.getSemantics(find.byType(DiaryEntryTile).first),
        isSemantics(isButton: true, hasTapAction: true),
      );
    });

    testWidgets('hears the question as a dialog', (tester) async {
      setScreen(tester, const Size(380, 1600));
      await open(tester, two());
      await tap(tester, find.text('Restore'));
      final title = tester.getSemantics(question);
      expect(title, isSemantics(isHeader: true, namesRoute: true));
      var node = title.parent;
      while (node != null && !node.flagsCollection.scopesRoute) {
        node = node.parent;
      }
      expect(node, isNotNull);
      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.label.isNotEmpty) node.label,
      ];
      expect(labels.first, 'Replace everything?');
      expect(labels, isNot(contains('17 hours so far')));
      expect(
        labels.indexOf('Keep what I have'),
        lessThan(labels.indexOf('Replace everything')),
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
    journey.deliverToNext(two());
    await tap(tester, find.text('Try again'));
    expect(find.text('17 hours so far'), findsOneWidget);
    journey.fail();
    await tester.pumpAndSettle();
    expect(find.text('17 hours so far'), findsOneWidget);
  });

  testWidgets('everything fits every screen', (tester) async {
    String filled(String words) =>
        String.fromCharCodes((words * 20).runes.take(120)).trim();
    final lines = [
      filled('A hard day that ended well. '),
      filled('मुश्किल दिन था मगर अच्छा गुज़रा। '),
      filled('مشکل دن تھا مگر اچھا گزرا۔ '),
      '',
    ];
    final long = begun(
      firstDay: 1,
      logs: <int, DayLog>{
        for (var day = 1; day <= 23; day++)
          day: closedLog(
            day,
            on: day,
            copy: planDay(day, title: day == 9 ? 'अभ्यास और धैर्य' : null),
            hours: day % 17,
            line: lines[day % 4],
          ),
      },
    );
    backups.onCheck = () async => const Err(
      'That backup was made by a newer version of Diya. Update the app first.',
    );
    for (final (size, scale) in screens) {
      final reason = '$size, $scale times';
      setScreen(tester, size, textScale: scale);
      await open(tester, begun());
      await expectReadable(tester, size, reason: reason);
      await open(tester, long);
      await expectReadable(tester, size, reason: reason);
      await tap(tester, find.text('Restore'));
      await expectReadable(tester, size, reason: '$reason, refused');
    }
  });

  testWidgets('the question fits every screen', (tester) async {
    for (final (size, scale) in screens) {
      setScreen(tester, size, textScale: scale);
      await open(tester, begun());
      await tap(tester, find.text('Restore'));
      await expectReadable(tester, size, reason: '$size, $scale times');
      await tap(tester, yes);
      expect(question, findsNothing);
    }
    expect(restored, hasLength(screens.length));
  });
}
