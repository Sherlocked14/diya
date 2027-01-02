import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/app/startup/startup_cubit.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/pages/verse_page.dart';
import 'package:diya/features/record/presentation/pages/record_page.dart';
import 'package:diya/features/record/presentation/widgets/diary_entry_tile.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/backup.dart';
import '../helpers/configure_offline.dart';
import '../helpers/database.dart';
import '../helpers/fake_bell.dart';
import '../helpers/fake_network.dart';
import '../helpers/lifecycle.dart';
import '../helpers/plan_days.dart';

/// These use the real repositories, wiring, files and a database file. Only
/// the share sheet and the file picker are not real.
void main() {
  late Directory folder;
  late File file;
  late DateTime now;
  late FakeBackupExchange exchange;
  late _Connections connections;
  late FakeNetwork network;
  late FakeBell bell;
  final field = find.byType(EditableText);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('diya_restore');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
    exchange = FakeBackupExchange();
    connections = _Connections();
    network = FakeNetwork();
    bell = FakeBell();
  });

  Future<void> configure() async {
    await getIt.reset();
    await configureOffline(
      openDatabase: () => NativeDatabase(file).interceptWith(connections),
      temporaryFolder: folder,
      network: network,
      exchange: exchange,
    );
    await getIt.unregister<Bell>();
    getIt.registerSingleton<Bell>(bell);
  }

  /// Lets the real database and files answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// Lets real files and the database answer until [isDone], however long this
  /// computer needs. Hardly any of the test's own time passes.
  Future<void> waitUntil(WidgetTester tester, bool Function() isDone) async {
    for (var i = 0; i < 1000 && !isDone(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(isDone(), isTrue);
  }

  bool isShown(Finder finder) => finder.evaluate().isNotEmpty;

  Future<void> launch(WidgetTester tester) async {
    await configure();
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
  }

  /// Starts the app after [prepare] has filled the database.
  Future<void> begin(
    WidgetTester tester,
    Future<void> Function(StoredJourney stored) prepare,
  ) async {
    await tester.runAsync(() async {
      await configure();
      await prepare(StoredJourney(getIt()));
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

  Future<RawTables> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => rawTables(getIt())))!;

  /// Makes a backup, and lets the owner pick a copy of it from now on.
  Future<void> export(WidgetTester tester) async {
    await tap(tester, find.text('Record'));
    final before = exchange.shared.length;
    await tap(tester, find.text('Export a backup'));
    await waitUntil(tester, () => exchange.shared.length > before);
    await settle(tester);
    final copy = exchange.shared.last.copySync('${folder.path}/kept.json');
    exchange.onPick = () async => copy;
  }

  Future<void> ask(WidgetTester tester) async {
    await tap(tester, find.text('Restore'));
    await waitUntil(tester, () => isShown(find.text('Replace everything?')));
    await settle(tester);
  }

  /// Says yes, and waits for the app to open on another database.
  Future<void> sayYes(WidgetTester tester) async {
    final old = getIt<AppDatabase>();
    await tester.tap(find.text('Replace everything'));
    await tester.pump();
    await waitUntil(
      tester,
      () => getIt<AppDatabase>() != old && isShown(find.text('Goals')),
    );
    await settle(tester);
  }

  Future<void> restore(WidgetTester tester) async {
    await tap(tester, find.text('Record'));
    await ask(tester);
    await sayYes(tester);
  }

  /// Comes to the question before Undo runs out on Goals.
  Future<void> askQuickly(WidgetTester tester) async {
    await tester.tap(find.text('Record'));
    await tester.pump();
    await tester.ensureVisible(find.text('Restore'));
    await tester.tap(find.text('Restore'));
    await waitUntil(tester, () => isShown(find.text('Replace everything?')));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> atNow(DateTime start, Future<void> Function() run) {
    now = start;
    return withClock(Clock(() => now), run);
  }

  Future<void> begun(StoredJourney stored) async {
    await stored.journey.start(firstDay: 4, on: const AppDate(2027, 1, 1));
    await stored.journey.setLit(4, 'd04-build', lit: true);
    await stored.closeDay(day: 4, hours: 9, line: 'It works.');
    await stored.beginNextDay();
  }

  testWidgets(
    'the bell of before goes, and a sitting in the backup gets its own',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, (stored) async {
        await begun(stored);
        await stored.sittings.begin(
          day: 5,
          targetId: 'd05-build',
          length: const Duration(minutes: 45),
        );
      });
      final set = bell.set;
      expect(set!.time, DateTime(2027, 1, 1, 20, 45));
      await export(tester);
      await restore(tester);
      expect(bell.calls, [set, 'cancel', set]);
    }),
  );

  testWidgets(
    'export, change things, restore: Today shows the old state, and still '
    'does after a restart',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      expect(find.text(planDay(5).title), findsOneWidget);
      final before = await stored(tester);
      await export(tester);

      await tap(tester, find.text('Today'));
      await tap(tester, find.text(planDay(5).targets.last.text));
      await tap(tester, find.text('Close the day'));
      await tester.enterText(field, 'Gone soon');
      await tap(tester, find.byType(DiyaButton));
      await tap(tester, find.text('Goals'));
      await tester.enterText(field, 'Walk');
      await tap(tester, find.byType(DiyaButton));
      final changed = await stored(tester);
      expect(changed['day_logs'], hasLength(2));
      expect(changed['goals'], hasLength(1));

      await restore(tester);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.text('Day 5 of 23'), findsOneWidget);
      expect(await stored(tester), before);

      await restart(tester);
      expect(find.text('Day 5 of 23'), findsOneWidget);
      expect(await stored(tester), before);
      await tap(tester, find.text('Record'));
      expect(find.text('9 hours so far'), findsOneWidget);
      expect(find.text('It works.'), findsOneWidget);
    }),
  );

  testWidgets(
    'a note, a lamp, a goal and a draft that are waiting go with the rest',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      final before = await stored(tester);
      await export(tester);

      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Close the day'));
      await tester.enterText(field, 'A draft');
      await tap(tester, find.text('Not yet'));

      await tap(tester, find.text('Goals'));
      await tester.enterText(field, 'Walk');
      await tap(tester, find.byType(DiyaButton));
      await tester.enterText(field, 'Half a goal');
      await tester.longPress(find.textContaining('Walk', findRichText: true));
      await tester.pump();
      expect(find.text('Undo'), findsOneWidget);

      await askQuickly(tester);
      // Asked for by hand, so that it is still under way at the yes.
      unawaited(
        getIt<JourneyRepository>()
            .setLit(5, 'late', lit: true)
            .onError((_, _) {}),
      );
      unawaited(
        getIt<JourneyRepository>().saveNote(5, 'late').onError((_, _) {}),
      );
      await sayYes(tester);

      expect(find.byType(TodayPage), findsOneWidget);
      expect(await stored(tester), before);
      await tester.pump(const Duration(seconds: 15));
      await settle(tester);
      expect(await stored(tester), before);

      await tap(tester, find.text('Goals'));
      expect(find.text('Undo').hitTestable(), findsNothing);
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Close the day'));
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
    }),
  );

  testWidgets(
    'nothing kept from before can write any more',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      final before = await stored(tester);
      await export(tester);
      final journey = getIt<JourneyRepository>();
      final db = getIt<AppDatabase>();
      await restore(tester);
      expect(getIt<AppDatabase>(), isNot(same(db)));
      final refusal = await tester.runAsync(() async {
        try {
          await journey.saveNote(5, 'Too late');
          return null;
        } on Object catch (error) {
          return error;
        }
      });
      expect(refusal, isNotNull);
      expect(await stored(tester), before);
    }),
  );

  testWidgets(
    'what the app itself kept from before is let go',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      final observer = Bloc.observer;
      final closed = <BlocBase<Object?>>[];
      Bloc.observer = _Closings(closed);
      addTearDown(() => Bloc.observer = observer);
      await begin(tester, begun);
      await export(tester);
      final router = GoRouter.of(tester.element(find.byType(RecordPage)));
      expect(closed.whereType<StartupCubit>(), isEmpty);
      await restore(tester);

      expect(closed.whereType<StartupCubit>(), hasLength(1));
      expect(
        () => router.routerDelegate.addListener(() {}),
        throwsFlutterError,
      );
      // Only one object looks for a newer plan on the way back.
      await waitUntil(tester, () => network.made == 2);
      now = now.add(const Duration(hours: 2));
      leaveAndComeBack(tester);
      await settle(tester);
      expect(network.made, 3);
    }),
  );

  testWidgets(
    'a journey with a day closed over an open one goes on, and can be restored',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, (stored) => stored.closeOverOpenDay());
      final before = await stored(tester);
      await export(tester);
      expect(find.text('8 hours so far'), findsOneWidget);
      await restore(tester);
      expect(await stored(tester), before);
      expect(find.text('Day 1 of 23'), findsOneWidget);
      await tap(tester, find.text('Plan'));
      await tap(tester, find.text(planDay(2).title));
      expect(find.byType(DayPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Back'));

      await tap(tester, find.text('Today'));
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.byType(DiyaButton));
      expect(find.text('${planDay(2).title} is closed.'), findsOneWidget);
      await tap(tester, find.text('Begin ${planDay(3).title} now'));
      expect(find.text('Day 3 of 23'), findsOneWidget);
      await tap(tester, find.text('Record'));
      expect(find.byType(DiaryEntryTile), findsNWidgets(2));
    }),
  );

  testWidgets(
    'if the database fails at the very end, nothing has changed and Record '
    'says so',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, (stored) async {
        await begun(stored);
        await stored.goals.add('Walk', .daily, const AppDate(2027, 1, 1));
        await stored.goals.setTicked(
          1,
          const AppDate(2027, 1, 1),
          ticked: true,
        );
      });
      await export(tester);
      await tap(tester, find.text('Today'));
      await tap(tester, find.text(planDay(5).targets.last.text));
      await tester.runAsync(
        () => failOn(getIt(), 'BEFORE INSERT ON goal_ticks'),
      );
      final before = await stored(tester);
      await restore(tester);

      const failure = 'The backup could not be restored. Nothing has changed.';
      expect(find.byType(RecordPage), findsOneWidget);
      expect(find.text(failure).hitTestable(), findsOneWidget);
      expect(await stored(tester), before);

      await tester.runAsync(
        () => getIt<AppDatabase>().customStatement('DROP TRIGGER broken'),
      );
      await restore(tester);
      expect(find.byType(TodayPage), findsOneWidget);
      await tap(tester, find.text('Record'));
      expect(find.text(failure), findsNothing);
    }),
  );

  testWidgets(
    'what was still waiting is kept if the backup cannot be restored',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, (stored) async {
        await begun(stored);
        await stored.goals.add('Walk', .daily, const AppDate(2027, 1, 1));
      });
      await export(tester);
      await tester.runAsync(() => failOn(getIt(), 'BEFORE INSERT ON goals'));
      await tap(tester, find.text('Goals'));
      await tester.longPress(find.textContaining('Walk', findRichText: true));
      await tester.pump();
      await askQuickly(tester);
      expect((await stored(tester))['goals']!.single['removed_on'], isNull);
      await sayYes(tester);
      expect(find.byType(RecordPage), findsOneWidget);
      expect(
        (await stored(tester))['goals']!.single['removed_on'],
        '2027-01-01',
      );
    }),
  );

  testWidgets(
    'if saving never ends, nothing is replaced',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      await export(tester);
      final before = await stored(tester);
      await ask(tester);
      connections.stuck = Completer();
      await tester.tap(find.text('Replace everything'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 9));
      expect(find.byType(RecordPage), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      connections.release();
      await waitUntil(tester, () => isShown(find.text('Goals')));
      await settle(tester);
      expect(
        find.text('The backup could not be restored. Nothing has changed.'),
        findsOneWidget,
      );
      expect(await stored(tester), before);
    }),
  );

  testWidgets(
    'the wall is all there is to see in between',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      await export(tester);
      await ask(tester);
      connections.stuck = Completer();
      await tester.tap(find.text('Replace everything'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(Text), findsNothing);
      expect(find.byType(Scaffold), findsOneWidget);
      connections.release();
      await waitUntil(tester, () => isShown(find.text('Goals')));
      await settle(tester);
      expect(find.byType(TodayPage), findsOneWidget);
    }),
  );

  testWidgets(
    'going away while the picker is open does no harm',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, begun);
      await export(tester);
      final before = await stored(tester);
      final choice = Completer<File?>();
      exchange.onPick = () => choice.future;
      await tap(tester, find.text('Restore'));
      await tap(tester, find.text('Today'));
      await tester.pumpWidget(const SizedBox());
      choice.complete(File('${folder.path}/kept.json'));
      await settle(tester);
      expect(await stored(tester), before);
      await tester.pumpWidget(const DiyaApp());
      await settle(tester);
      expect(find.byType(TodayPage), findsOneWidget);
    }),
  );

  testWidgets(
    'a finished plan leads from Today to Record, and on to a verse',
    (tester) => atNow(DateTime(2027, 1, 1, 20), () async {
      await begin(tester, (stored) async {
        await stored.journey.start(firstDay: 22, on: const AppDate(2027, 1, 1));
        await stored.closeDay(day: 22, hours: 3, line: '');
        await stored.beginNextDay();
        await stored.closeDay(day: 23, hours: 4, line: 'The end.');
      });
      await tap(tester, find.text('See the whole record'));
      expect(find.byType(RecordPage), findsOneWidget);
      expect(find.text('7 hours in all'), findsOneWidget);
      await tap(tester, find.text('The end.'));
      expect(find.byType(VersePage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(VersePage), findsNothing);
      expect(find.byType(RecordPage).hitTestable(), findsOneWidget);
      expect(find.byType(StartPage), findsNothing);
    }),
  );
}

/// The way to the database, which the test can block.
class _Connections extends QueryInterceptor {
  /// While set, reading waits for it.
  Completer<void>? stuck;

  void release() {
    stuck!.complete();
    // Waiting for it outside the test's own clock would never end.
    stuck = null;
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await stuck?.future;
    return await super.runSelect(executor, statement, args);
  }
}

/// Remembers every cubit that closes.
class _Closings extends BlocObserver {
  const new(this.closed);

  final List<BlocBase<Object?>> closed;

  @override
  void onClose(BlocBase<Object?> bloc) {
    super.onClose(bloc);
    closed.add(bloc);
  }
}
