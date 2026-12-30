import 'dart:async';
import 'dart:io';

import 'package:diya/app/injection.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/screen/screen_awake.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/configure_offline.dart';
import '../helpers/database.dart';
import '../helpers/fake_network.dart';
import '../helpers/plan_json.dart';

void main() {
  setUp(configureOffline);
  tearDown(getIt.reset);

  test('starting the app does not open the database', () {
    expect(getIt.isRegistered<AppDatabase>(), isTrue);
    expect(getIt.checkLazySingletonInstanceExists<AppDatabase>(), isFalse);
  });

  test('every interface has one implementation', () async {
    // The real database needs a phone.
    await getIt.unregister<AppDatabase>();
    getIt.registerSingleton(memoryDatabase());

    expect(getIt<PlanDayCodec>(), same(getIt<PlanDayCodec>()));
    expect(getIt<PlanRepository>(), same(getIt<PlanRepository>()));
    expect(getIt<JourneyRepository>(), same(getIt<JourneyRepository>()));
    expect(getIt<SittingRepository>(), same(getIt<SittingRepository>()));
    expect(getIt<GoalsRepository>(), same(getIt<GoalsRepository>()));
    expect(getIt<BackupRepository>(), same(getIt<BackupRepository>()));
    expect(getIt<BackupExchange>(), same(getIt<BackupExchange>()));
    expect(getIt<ScreenAwake>(), same(getIt<ScreenAwake>()));
    expect(getIt<Bell>(), same(getIt<Bell>()));
    expect(await getIt<JourneyRepository>().watch().first, isNull);
  });

  group('on a phone', () {
    late Directory phone;

    setUp(() async {
      phone = Directory.systemTemp.createTempSync('diya_phone');
      addTearDown(() => phone.deleteSync(recursive: true));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
            ..setMockMethodCallHandler(channel, (call) async {
              // Each kind of folder has the name of the call that asks for it.
              final folder = Directory('${phone.path}/${call.method}');
              return (folder..createSync()).path;
            });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await getIt.reset();
    });

    test('a downloaded plan is kept in the support folder, which Android never '
        'empties by itself', () async {
      final network = FakeNetwork()..serve(planText(2));
      await configureDependencies(createDio: network.createDio);
      final plan = getIt<PlanRepository>();
      await plan.load();
      await plan.refresh();
      expect(
        phone.listSync(recursive: true).whereType<File>().map((f) => f.path),
        ['${phone.path}/getApplicationSupportDirectory/plan.json'],
      );
    });

    test('a backup is written to the temporary folder, which Android may '
        'empty', () async {
      await configureDependencies(openDatabase: NativeDatabase.memory);
      const today = AppDate(2027, 1, 1);
      await getIt<JourneyRepository>().start(firstDay: 1, on: today);
      expect(await getIt<BackupRepository>().export(), isA<Ok<File>>());
      final file = phone.listSync(recursive: true).whereType<File>().single;
      expect(file.path, startsWith('${phone.path}/getTemporaryDirectory/'));
    });
  });

  test('retiring waits for what is being saved, and for the database to '
      'close', () async {
    final slow = _SlowDatabase();
    await getIt.reset();
    await configureOffline(
      openDatabase: () => NativeDatabase.memory().interceptWith(slow),
    );
    final journey = getIt<JourneyRepository>();
    await journey.watch().first;
    var isSaved = false;
    var isRetired = false;
    final saved = journey.saveNote(5, 'Last').then((_) => isSaved = true);
    final retired = retireDependencies().then((_) => isRetired = true);
    await pumpEventQueue();
    expect((isSaved, isRetired), (false, false));
    slow.save.complete();
    await pumpEventQueue();
    expect((isSaved, isRetired), (true, false));
    slow.closing.complete();
    await Future.wait([saved, retired]);

    expect(getIt<JourneyRepository>(), isNot(same(journey)));
    await expectLater(journey.saveNote(5, 'Too late'), throwsStateError);
  });
}

/// Saves and closes only when the test lets it.
class _SlowDatabase extends QueryInterceptor {
  final save = Completer<void>();
  final closing = Completer<void>();

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await save.future;
    return await super.runInsert(executor, statement, args);
  }

  @override
  Future<void> close(QueryExecutor inner) async {
    await closing.future;
    await super.close(inner);
  }
}
