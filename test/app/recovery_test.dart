import 'dart:async';
import 'dart:io';

import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/presentation/pages/start_page.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/plan_days.dart';

final Finder _failure = find.text('Diya could not open your progress');

/// These use the real repositories, database and wiring. Only the moment of
/// opening goes wrong.
void main() {
  late File file;
  late List<_Closing> connections;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('diya_recovery');
    addTearDown(() => folder.deleteSync(recursive: true));
    addTearDown(getIt.reset);
    file = File('${folder.path}/diya.sqlite');
    connections = [];
  });

  QueryExecutor openFile() {
    final closing = _Closing();
    connections.add(closing);
    return NativeDatabase(file).interceptWith(closing);
  }

  /// Opens lazily as the phone does, with [first] in place of the first try.
  QueryExecutor Function() failingOnce(
    FutureOr<QueryExecutor> Function() first, {
    void Function()? onOpen,
  }) {
    var tries = 0;
    return () => LazyDatabase(() {
      onOpen?.call();
      return ++tries == 1 ? first() : openFile();
    });
  }

  /// Lets the real database and plan file answer.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      await tester.pump();
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const DiyaApp());
    await settle(tester);
  }

  Future<void> tryAgain(WidgetTester tester) async {
    await tester.tap(find.text('Try again'));
    await settle(tester);
  }

  /// Opens, but cannot make its tables. Drift remembers that for good.
  QueryExecutor readOnly() =>
      NativeDatabase(file, setup: (db) => db.execute('PRAGMA query_only = ON'));

  Never refuse() => throw const FileSystemException('locked');

  testWidgets('a database that will not open at first opens on a retry', (
    tester,
  ) async {
    await configureDependencies(openDatabase: failingOnce(refuse));
    await open(tester);
    expect(_failure, findsOneWidget);
    await tryAgain(tester);
    expect(_failure, findsNothing);
    expect(find.byType(StartPage), findsOneWidget);
  });

  testWidgets('so does one whose first set-up fails, and the old is closed', (
    tester,
  ) async {
    await configureDependencies(
      openDatabase: failingOnce(() {
        final closing = _Closing();
        connections.add(closing);
        return readOnly().interceptWith(closing);
      }),
    );
    await open(tester);
    expect(_failure, findsOneWidget);
    await tryAgain(tester);
    expect(find.byType(StartPage), findsOneWidget);
    expect(connections.map((c) => c.closes), [1, 0]);
  });

  testWidgets('saved progress is all there after a retry', (tester) async {
    late final JourneyProgress saved;
    await tester.runAsync(() async {
      await configureDependencies(openDatabase: openFile);
      final journey = getIt<JourneyRepository>();
      const today = AppDate(2027, 1, 5);
      await journey.start(firstDay: 4, on: const AppDate(2027, 1, 4));
      await journey.setLit(5, 'd05-build', lit: true);
      await journey.saveNote(5, 'नोट');
      await journey.close(day: planDay(4), hours: 9, line: 'Hard', on: today);
      saved = (await journey.watch().first)!;
      await getIt<AppDatabase>().close();
      await getIt.reset();
    });

    await configureDependencies(openDatabase: failingOnce(refuse));
    await open(tester);
    await tryAgain(tester);
    expect(find.text('Record'), findsOneWidget);
    final kept = await tester.runAsync(
      () => getIt<JourneyRepository>().watch().first,
    );
    expect(kept, saved);
  });

  testWidgets('a plan file that will not load at first loads on a retry', (
    tester,
  ) async {
    await configureDependencies(
      openDatabase: openFile,
      assets: _FailsOnceBundle(),
    );
    await open(tester);
    expect(_failure, findsOneWidget);
    await tryAgain(tester);
    expect(find.byType(StartPage), findsOneWidget);
  });

  testWidgets('an opening that hangs does not block a retry, and is closed if '
      'it ever finishes', (tester) async {
    final stuck = Completer<QueryExecutor>();
    await configureDependencies(openDatabase: failingOnce(() => stuck.future));
    await open(tester);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(_failure, findsOneWidget);
    await tryAgain(tester);
    expect(find.byType(StartPage), findsOneWidget);

    final [current] = connections;
    stuck.complete(openFile());
    await settle(tester);
    expect(connections.last.closes, 1);
    expect(current.closes, 0);
    expect(find.byType(StartPage), findsOneWidget);
  });

  testWidgets('a close that throws does not block a retry', (tester) async {
    await configureDependencies(
      openDatabase: failingOnce(
        () => readOnly().interceptWith(_Closing(failClose: true)),
      ),
    );
    await open(tester);
    await tryAgain(tester);
    expect(find.byType(StartPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid taps start one retry, and the page stays while it runs', (
    tester,
  ) async {
    var tries = 0;
    final second = Completer<QueryExecutor>();
    await configureDependencies(
      openDatabase: () =>
          LazyDatabase(() => ++tries == 1 ? refuse() : second.future),
    );
    await open(tester);
    final page = tester.element(_failure);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Try again'));
    }
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(tester.element(_failure), same(page));
      await tester.tap(find.text('Try again'));
    }
    await settle(tester);
    expect(tries, 2);

    second.complete(openFile());
    await settle(tester);
    expect(find.byType(StartPage), findsOneWidget);
  });
}

/// Counts closes, and fails them if told to.
class _Closing extends QueryInterceptor {
  new({this.failClose = false});

  final bool failClose;
  int closes = 0;

  @override
  Future<void> close(QueryExecutor inner) async {
    closes++;
    await super.close(inner);
    if (failClose) throw StateError('cannot close');
  }
}

/// Remembers what it has loaded, as the app's own bundle does.
class _FailsOnceBundle extends CachingAssetBundle {
  bool _hasFailed = false;

  @override
  Future<ByteData> load(String key) async {
    if (!_hasFailed) {
      _hasFailed = true;
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(File(key).readAsBytesSync());
  }
}
