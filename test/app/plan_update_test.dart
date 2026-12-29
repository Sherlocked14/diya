import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/close_day_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/widgets/plan_day_tile.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:diya/shared/widgets/sky_window.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';
import '../helpers/fake_network.dart';
import '../helpers/lifecycle.dart';
import '../helpers/plan_days.dart';
import '../helpers/plan_json.dart';

const _hour = Duration(hours: 1);

/// These use the real repositories, wiring, database file and plan cache. Only
/// the answers from GitHub are made up.
void main() {
  late Directory folder;
  late FakeNetwork network;
  late DateTime now;
  final field = find.byType(EditableText);
  final day9 = planDay(9);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('diya_update');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    network = FakeNetwork();
    now = DateTime(2027, 1, 8, 20);
  });

  /// Revision 2: Day 8 has another name, Day 9 lacks its third target, and Day
  /// 10 has another name and something else to make.
  String secondRevision() => planText(2, (json) {
    final days = objects(json, 'days');
    days[7]['title'] = 'Renamed';
    objects(days[8], 'targets').removeAt(2);
    days[9]['title'] = 'Changed';
    days[9]['make'] = 'Something else.';
  });

  /// Lets the real database, plan file and cache answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// Saving a plan takes many steps on a real disk, so this waits for the
  /// result instead of a number of frames.
  Future<void> settleUntil(WidgetTester tester, bool Function() isDone) async {
    for (var i = 0; i < 100 && !isDone(); i++) {
      await settle(tester);
    }
    expect(isDone(), isTrue);
  }

  Future<void> configure() => configureOffline(
    openDatabase: () => NativeDatabase(File('${folder.path}/diya.sqlite')),
    network: network,
    cacheFolder: folder,
  );

  Future<void> launch(WidgetTester tester) async {
    await getIt.reset();
    await configure();
    await tester.pumpWidget(const DiyaApp());
    await settleUntil(tester, () => find.text('Plan').evaluate().isNotEmpty);
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
  }

  Future<void> beginOnDay8(WidgetTester tester) async {
    await tester.runAsync(() async {
      await configure();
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

  Finder inTile(int day, String text) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is PlanDayTile && widget.row.number == day,
    ),
    matching: find.text(text),
  );

  Future<void> atNow(Future<void> Function() run) =>
      withClock(Clock(() => now), run);

  testWidgets(
    'an update reaches the open and future days, and stays after an offline '
    'restart',
    (tester) => atNow(() async {
      await beginOnDay8(tester);
      await tap(tester, find.text('Close the day'));
      await tap(tester, find.byType(DiyaButton));
      await tap(tester, find.text('Begin Spectrum now'));
      final [_, kept, gone, ...] = day9.targets;
      await tap(tester, find.text(kept.text));
      await tap(tester, find.text(gone.text));

      Future<void> expectUpdated() async {
        expect(find.text('Day 9 of 23'), findsOneWidget);
        expect(find.text(gone.text), findsNothing);
        for (final target in day9.targets) {
          if (target == gone) continue;
          expect(
            tester.getSemantics(find.text(target.text)),
            isSemantics(hasToggledState: true, isToggled: target == kept),
            reason: target.text,
          );
        }
        final lamps = tester.widget<SkyWindow>(find.byType(SkyWindow)).lamps;
        expect(lamps, hasLength(day9.targets.length - 1));
        expect(lamps.where((isLit) => isLit), hasLength(1));

        await tap(tester, find.text('Plan'));
        expect(inTile(8, 'SyncKit'), findsOneWidget);
        expect(inTile(10, 'Changed'), findsOneWidget);
        expect(find.text('Renamed'), findsNothing);
        for (final (day, title, make) in [
          (8, 'SyncKit', planDay(8).make),
          (10, 'Changed', 'Something else.'),
        ]) {
          await tap(tester, inTile(day, title));
          expect(find.byType(DayPage), findsOneWidget);
          expect(find.text(title), findsOneWidget);
          expect(find.text(make), findsOneWidget);
          await tap(tester, find.text('Back'));
        }
        await tap(tester, find.text('Today'));
      }

      network.serve(secondRevision());
      now = now.add(_hour);
      leaveAndComeBack(tester);
      await settleUntil(tester, () => find.text(gone.text).evaluate().isEmpty);
      await expectUpdated();

      network.answer = null;
      await restart(tester);
      await expectUpdated();
    }),
  );

  /// Opens [page] while GitHub is still answering, and then lets it answer.
  Future<void> updateDuring(
    WidgetTester tester,
    Future<void> Function() page,
  ) async {
    final answer = Completer<ResponseBody>();
    network.answer = () => answer.future;
    await beginOnDay8(tester);
    expect(network.requests, hasLength(1));
    await page();
    answer.complete(ResponseBody.fromString(secondRevision(), 200));
    await settleUntil(
      tester,
      () => find.textContaining('Renamed').evaluate().isNotEmpty,
    );
  }

  testWidgets(
    'a half-typed note goes on as if nothing had happened',
    (tester) => atNow(() async {
      await updateDuring(tester, () async {
        await tap(tester, find.text('Open the day’s page'));
        await tester.enterText(field, 'Half a sen');
        tester.widget<EditableText>(field).controller.selection =
            const TextSelection.collapsed(offset: 4);
      });
      expect(find.byType(DayPage), findsOneWidget);
      final editable = tester.widget<EditableText>(field);
      expect(editable.controller.text, 'Half a sen');
      expect(editable.controller.selection.baseOffset, 4);
      expect(editable.focusNode.hasFocus, isTrue);
      await tap(tester, find.text('Back'));
      final progress = await tester.runAsync(
        () => getIt<JourneyRepository>().watch().first,
      );
      expect(progress!.notes[8], 'Half a sen');
    }),
  );

  testWidgets(
    'an open closing page keeps its hours and line',
    (tester) => atNow(() async {
      await updateDuring(tester, () async {
        await tap(tester, find.text('Close the day'));
        await tap(tester, find.bySemanticsLabel('More hours'));
        await tester.enterText(field, 'It syncs');
      });
      expect(find.byType(CloseDayPage), findsOneWidget);
      expect(find.text('Close Renamed'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      final editable = tester.widget<EditableText>(field);
      expect(editable.controller.text, 'It syncs');
      expect(editable.focusNode.hasFocus, isTrue);

      // The copy that is saved is the day as it was shown.
      await tap(tester, find.byType(DiyaButton));
      expect(find.text('Renamed is closed.'), findsOneWidget);
    }),
  );

  testWidgets(
    'nothing about the network is made before the first screen',
    (tester) => atNow(() async {
      await tester.runAsync(configure);
      await tester.pumpWidget(const DiyaApp());
      for (var i = 0; i < 20 && !tester.binding.sendFramesToEngine; i++) {
        expect(network.made, 0);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
      await settleUntil(tester, () => find.text('Begin').evaluate().isNotEmpty);
      expect(network.made, 1);
    }),
  );
}
