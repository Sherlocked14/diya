import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/presentation/pages/goals_page.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_cubit.dart';
import 'package:diya/features/journey/presentation/pages/close_day_page.dart';
import 'package:diya/features/journey/presentation/pages/lotus_page.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:diya/features/journey/presentation/pages/today_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';
import '../helpers/fake_bell.dart';

/// These use the real repositories, wiring and a database file. Only the
/// phone's bell is not real.
void main() {
  const build = (day: 8, targetId: 'd08-build');
  const practise = (day: 8, targetId: 'd08-practise');

  late File file;
  late DateTime now;
  late FakeBell bell;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_bell');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
    now = DateTime(2027, 1, 1, 10);
    bell = FakeBell();
  });

  /// Lets the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> configure() async {
    await getIt.reset();
    await configureOffline(openDatabase: () => NativeDatabase(file));
    await getIt.unregister<Bell>();
    getIt.registerSingleton<Bell>(bell);
  }

  /// Opens the app on day 8, which has begun unless told otherwise.
  Future<void> launch(WidgetTester tester, {bool hasBegun = true}) async {
    if (hasBegun) {
      await tester.runAsync(() async {
        await configure();
        await getIt<JourneyRepository>().start(
          firstDay: 8,
          on: AppDate.of(now),
        );
        await getIt<AppDatabase>().close();
      });
    }
    await configure();
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> tapBell(WidgetTester tester, BellPlace place) async {
    bell.tap(place);
    await settle(tester);
  }

  void check(String description, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        description,
        (tester) => withClock(Clock(() => now), () => body(tester)),
      );

  final lotus = find.byType(LotusPage, skipOffstage: false);
  final today = find.byType(TodayPage);
  final sitWithBuild = find.descendant(
    of: find.byKey(const ValueKey('d08-build')),
    matching: find.text('Sit'),
  );

  BellPlace shownLotus(WidgetTester tester) {
    final cubit = tester.element(lotus).read<LotusCubit>();
    return (day: cubit.day, targetId: cubit.targetId);
  }

  check('Begin sets it, Pause cancels it, and Go on sets it again', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, sitWithBuild);
    await tap(tester, find.text('Begin'));
    expect(bell.set!.time, DateTime(2027, 1, 1, 10, 45));
    expect(bell.set!.place, build);

    now = now.add(const Duration(minutes: 20));
    await tester.pump(const Duration(minutes: 1));
    await tap(tester, find.text('Pause'));
    expect(bell.calls.last, 'cancel');

    now = now.add(const Duration(minutes: 40));
    await tap(tester, find.text('Go on'));
    expect(bell.set!.time, DateTime(2027, 1, 1, 11, 25));
  });

  check('closing the day cancels it', (tester) async {
    await launch(tester);
    await tester.runAsync(
      () => getIt<SittingRepository>().begin(
        day: 8,
        targetId: 'd08-build',
        length: const Duration(minutes: 45),
      ),
    );
    await settle(tester);
    expect(bell.set, isNotNull);

    now = now.add(const Duration(minutes: 20));
    await tap(tester, find.text('Close the day'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(CloseDayPage),
        matching: find.byType(DiyaButton),
      ),
    );
    expect(find.byType(CloseDayPage), findsNothing);
    expect(bell.calls.last, 'cancel');
  });

  group('a tap', () {
    check('opens the lotus over Today', (tester) async {
      await launch(tester);
      await tap(tester, find.text('Goals'));
      await tapBell(tester, build);
      expect(shownLotus(tester), build);
      await tap(tester, find.text('Back'));
      expect(lotus, findsNothing);
      expect(today, findsOneWidget);
    });

    check('leaves the closing page, which keeps its line', (tester) async {
      await launch(tester);
      await tap(tester, find.text('Close the day'));
      await tester.enterText(find.byType(EditableText), 'A good day');
      await tapBell(tester, build);
      expect(shownLotus(tester), build);
      await tap(tester, find.text('Back'));
      expect(find.byType(CloseDayPage), findsNothing);
      await tap(tester, find.text('Close the day'));
      expect(find.text('A good day'), findsOneWidget);
    });

    check('does nothing if that lotus is shown', (tester) async {
      await launch(tester);
      await tap(tester, sitWithBuild);
      final page = tester.element(lotus);
      await tapBell(tester, build);
      expect(tester.element(lotus), same(page));
    });

    check("takes the place of another lamp's lotus", (tester) async {
      await launch(tester);
      await tap(tester, sitWithBuild);
      await tapBell(tester, practise);
      expect(shownLotus(tester), practise);
      await tap(tester, find.text('Back'));
      expect(today, findsOneWidget);
    });

    check('for a day that is over, or a lamp that is gone, opens Today', (
      tester,
    ) async {
      await launch(tester);
      for (final place in [
        (day: 7, targetId: 'd07-build'),
        (day: 8, targetId: 'gone'),
      ]) {
        await tap(tester, find.text('Goals'));
        await tapBell(tester, place);
        expect(lotus, findsNothing, reason: '$place');
        expect(today, findsOneWidget, reason: '$place');
      }
    });

    check('for a day that no plan has changes nothing', (tester) async {
      await launch(tester);
      await tap(tester, find.text('Goals'));
      for (final day in [0, 99]) {
        await tapBell(tester, (day: day, targetId: 'd08-build'));
        expect(find.byType(GoalsPage), findsOneWidget);
      }
    });

    check('before the journey has begun changes nothing', (tester) async {
      await launch(tester, hasBegun: false);
      await tapBell(tester, build);
      expect(find.byType(StartPage), findsOneWidget);
      expect(lotus, findsNothing);
    });
  });

  check('it is let go when the app goes', (tester) async {
    await launch(tester);
    expect(bell.isListenedTo, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(bell.isListenedTo, isFalse);
  });
}
