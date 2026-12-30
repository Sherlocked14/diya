import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/lotus_page.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_scene.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/configure_offline.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late File file;
  late DateTime now;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_sitting');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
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

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Moves the clock, and lets the app notice.
  Future<void> pass(WidgetTester tester, int minutes) async {
    now = now.add(Duration(minutes: minutes));
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
  }

  double openness(WidgetTester tester) =>
      tester.widget<LotusScene>(find.byType(LotusScene)).openness();

  final row = find.byKey(const ValueKey('d08-build'));
  Finder inRow(String text) =>
      find.descendant(of: row, matching: find.text(text));

  testWidgets('a whole sitting, from Today to the lit lamp', (tester) async {
    now = DateTime(2027, 1, 1, 10);
    await withClock(Clock(() => now), () async {
      await tester.runAsync(() async {
        await configureOffline(openDatabase: () => NativeDatabase(file));
        await getIt<JourneyRepository>().start(
          firstDay: 8,
          on: AppDate.of(now),
        );
        await getIt<AppDatabase>().close();
      });
      await launch(tester);

      await tap(tester, inRow('Sit'));
      expect(find.byType(LotusPage), findsOneWidget);
      await tap(tester, find.text('Begin'));
      await pass(tester, 20);
      expect(find.text('25 minutes left'), findsOneWidget);
      await tap(tester, find.text('Back'));
      expect(inRow('25 min left'), findsOneWidget);

      // It went on opening while the app was closed.
      now = now.add(const Duration(minutes: 5));
      await restart(tester);
      await tap(tester, inRow('20 min left'));
      expect(openness(tester), closeTo(25 / 45, 1e-9));

      await tap(tester, find.text('Pause'));
      await pass(tester, 60);
      expect(find.text('20 minutes left, resting'), findsOneWidget);
      await tap(tester, find.text('Go on'));
      await pass(tester, 20);
      expect(find.text('The lotus is open'), findsOneWidget);
      expect(openness(tester), 1);

      await tap(tester, find.text('Light the lamp'));
      expect(find.text('Light the lamp'), findsNothing);
      await tap(tester, find.text('Back'));
      expect(find.byType(LotusPage), findsNothing);
      expect(inRow('45 min'), findsOneWidget);
      expect(
        tester.getSemantics(
          find.descendant(of: row, matching: find.byType(Pressable)).first,
        ),
        isSemantics(hasToggledState: true, isToggled: true),
      );
    });
  });
}
