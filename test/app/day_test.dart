import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/features/plan/presentation/pages/day_page.dart';
import 'package:diya/features/plan/presentation/pages/verse_page.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';
import '../helpers/plan_days.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;
  final items = [for (final item in planDay(8).reading) item.text];
  final field = find.byType(EditableText);

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_day');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
  });

  /// Lets the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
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

  Future<void> beginOnDay8(WidgetTester tester) => tester.runAsync(() async {
    await configureOffline(openDatabase: () => NativeDatabase(file));
    final today = AppDate.of(clock.now());
    await getIt<JourneyRepository>().start(firstDay: 8, on: today);
    await getIt<AppDatabase>().close();
  });

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await settle(tester);
  }

  void expectToggled(WidgetTester tester, String text, {required bool isOn}) =>
      expect(
        tester.getSemantics(find.text(text)),
        isSemantics(hasToggledState: true, isToggled: isOn),
        reason: text,
      );

  testWidgets('the note and the ticks are there after the app restarts', (
    tester,
  ) async {
    await beginOnDay8(tester);
    await launch(tester);
    await tap(tester, 'Open the day’s page');
    await tap(tester, items.first);
    await tester.enterText(field, 'Keep this. यह भी।');
    // Gone at once: no pause in typing, no way back.
    await restart(tester);

    await tap(tester, 'Open the day’s page');
    expectToggled(tester, items[0], isOn: true);
    expectToggled(tester, items[1], isOn: false);
    expect(
      tester.widget<EditableText>(field).controller.text,
      'Keep this. यह भी।',
    );

    await tap(tester, items[1]);
    await tap(tester, items[2]);
    await tap(tester, 'Back');
    expect(find.byType(DayPage), findsNothing);
    expectToggled(tester, 'Read', isOn: true);
  });

  testWidgets('Back returns to the tab, or to Today when there is none', (
    tester,
  ) async {
    await beginOnDay8(tester);
    await launch(tester);
    final router = GoRouter.of(tester.element(find.byType(TodayPage)));
    for (final (location, page) in [
      (const DayRoute(4).location, DayPage),
      (const VerseRoute(4).location, VersePage),
    ]) {
      router.go('/goals');
      await settle(tester);
      unawaited(router.push(location));
      await settle(tester);
      expect(find.byType(page), findsOneWidget);
      await tap(tester, 'Back');
      expect(router.state.uri.path, '/goals');

      router.go(location);
      await settle(tester);
      expect(find.byType(page), findsOneWidget);
      await tap(tester, 'Back');
      expect(find.byType(TodayPage), findsOneWidget);
    }
  });

  testWidgets('one day in place of another has its own note', (tester) async {
    await beginOnDay8(tester);
    await launch(tester);
    final router = GoRouter.of(tester.element(find.byType(TodayPage)))
      ..go(const DayRoute(8).location);
    await settle(tester);
    await tester.enterText(field, 'about SyncKit');
    router.go(const DayRoute(9).location);
    await settle(tester);
    expect(find.text('Spectrum'), findsOneWidget);
    expect(tester.widget<EditableText>(field).controller.text, isEmpty);

    router.go(const DayRoute(8).location);
    await settle(tester);
    expect(tester.widget<EditableText>(field).controller.text, 'about SyncKit');

    router.go(const VerseRoute(8).location);
    await settle(tester);
    router.go(const VerseRoute(9).location);
    await settle(tester);
    expect(find.text(planDay(9).verse.meaning), findsOneWidget);
  });

  testWidgets('two quick taps open one page, and it can be opened again', (
    tester,
  ) async {
    await beginOnDay8(tester);
    await launch(tester);
    for (final (link, inside) in [
      ('Open the day’s page', 'Back'),
      ('Mirza Ghalib', 'Back'),
      ('Close the day', 'Close the day'),
    ]) {
      final target = find.descendant(
        of: find.byType(TodayPage),
        matching: find.text(link),
      );
      for (final isNextFrame in [false, true]) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final at = tester.getCenter(target);
        await tester.tapAt(at);
        if (isNextFrame) await tester.pump();
        await tester.tapAt(at);
        await settle(tester);
        expect(find.byType(TodayPage), findsNothing, reason: link);
        expect(find.text(inside), findsOneWidget, reason: link);

        // One step back is Today again.
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.byType(TodayPage), findsOneWidget, reason: link);

        // While the page is still sliding away.
        await tester.tapAt(tester.getCenter(target));
        await settle(tester);
        expect(find.byType(TodayPage), findsNothing, reason: link);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.byType(TodayPage), findsOneWidget, reason: link);
      }
    }
  });
}
