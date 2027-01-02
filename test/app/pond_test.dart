import 'dart:io';

import 'package:clock/clock.dart';
import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/journey/presentation/pages/pond_page.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:diya/features/record/presentation/pages/record_page.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/configure_offline.dart';

/// These use the real repositories, wiring and a database file.
void main() {
  late Directory folder;
  late File file;
  late DateTime now;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('diya_pond');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
    now = DateTime(2027, 1, 1, 10);
  });

  /// Lets the real database answer. The pond never stands still, so this does
  /// not wait until it does.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// A sitting of 45 minutes with a lamp of day 8, and Record open after it.
  Future<void> sitAndOpenRecord(WidgetTester tester) async {
    await tester.runAsync(() async {
      await getIt.reset();
      await configureOffline(
        openDatabase: () => NativeDatabase(file),
        temporaryFolder: folder,
      );
      await getIt<JourneyRepository>().start(firstDay: 8, on: AppDate.of(now));
      await getIt<SittingRepository>().begin(
        day: 8,
        targetId: 'd08-build',
        length: const Duration(minutes: 45),
      );
      now = now.add(const Duration(hours: 1));
      await getIt<AppDatabase>().close();
      await getIt.reset();
    });
    await configureOffline(
      openDatabase: () => NativeDatabase(file),
      temporaryFolder: folder,
    );
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
    await tester.tap(find.text('Record'));
    await settle(tester);
  }

  final strip = find.descendant(
    of: find.byType(RecordPage),
    matching: find.text('1 lotus, 45 min'),
  );

  testWidgets('a sitting leaves a lotus, which Record leads to', (
    tester,
  ) async {
    await withClock(Clock(() => now), () async {
      await sitAndOpenRecord(tester);
      await tester.tap(strip);
      await settle(tester);
      expect(find.byType(PondPage), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^45 minutes with ')));
      await settle(tester);
      expect(find.textContaining('45 minutes with '), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(PondPage), findsNothing);
      expect(strip, findsOneWidget);
    });
  });

  testWidgets('closing and reopening the day keeps it', (tester) async {
    await withClock(Clock(() => now), () async {
      await sitAndOpenRecord(tester);
      await tester.runAsync(
        () => getIt<CloseDay>()(day: 8, hours: 1, line: ''),
      );
      await settle(tester);
      expect(strip, findsOneWidget);
      await tester.runAsync(() => getIt<ReopenDay>()(8));
      await settle(tester);
      expect(strip, findsOneWidget);
    });
  });

  testWidgets('a backup brings its lotuses', (tester) async {
    await withClock(Clock(() => now), () async {
      await sitAndOpenRecord(tester);
      final backups = getIt<BackupRepository>();
      final db = getIt<AppDatabase>();
      late Result<File> saved;
      await tester.runAsync(() async {
        saved = await backups.export();
        await db.delete(db.sittings).go();
      });
      await settle(tester);
      expect(strip, findsNothing);

      await tester.runAsync(() async {
        final checked = await backups.check((saved as Ok<File>).value);
        await backups.restore((checked as Ok<Backup>).value);
      });
      await settle(tester);
      expect(strip, findsOneWidget);
    });
  });
}
