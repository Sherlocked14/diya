import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/cubits/today_cubit.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_today');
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

  void expectLit(WidgetTester tester, Map<String, bool> lamps) {
    for (final MapEntry(key: text, value: isLit) in lamps.entries) {
      expect(
        tester.getSemantics(find.text(text)),
        isSemantics(label: text, hasToggledState: true, isToggled: isLit),
      );
    }
  }

  testWidgets('a lamp is still lit after the app restarts', (tester) async {
    await beginOnDay8(tester);
    await launch(tester);
    await tap(tester, 'Build SyncKit');
    await tap(tester, 'Read');
    const lamps = {
      'Read': true,
      'Practise the syntax': false,
      'Build SyncKit': true,
      'Push to GitHub': false,
    };
    expectLit(tester, lamps);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(getIt<AppDatabase>().close);
    await launch(tester);
    expectLit(tester, lamps);
  });

  testWidgets('its pages open over the tabs, and back returns to it', (
    tester,
  ) async {
    await beginOnDay8(tester);
    await launch(tester);
    for (final (link, page) in [
      ('Open the day’s page', 'Day 8. A sync engine you will reuse.'),
      ('Close the day', 'Close the day'),
      (
        'Mirza Ghalib',
        '1797 to 1869. Famous now, in debt for most of his life.',
      ),
    ]) {
      await tap(tester, link);
      expect(find.byType(TodayPage), findsNothing, reason: link);
      expect(find.text(page), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(TodayPage), findsOneWidget, reason: link);
      expect(find.text('Record'), findsOneWidget);
    }
  });

  testWidgets('one cubit serves the tab for as long as the app is open', (
    tester,
  ) async {
    await beginOnDay8(tester);
    await launch(tester);
    TodayCubit cubit() =>
        tester.element(find.byType(TodayPage)).read<TodayCubit>();
    final first = cubit();
    await tester.tap(find.text('Goals'));
    await settle(tester);
    expect(first.isClosed, isFalse);
    await tester.tap(find.text('Today'));
    await settle(tester);
    expect(cubit(), same(first));

    await tester.pumpWidget(const SizedBox());
    expect(first.isClosed, isTrue);
  });
}
