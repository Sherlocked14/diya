import 'dart:io';

import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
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
    expect(getIt<GoalsRepository>(), same(getIt<GoalsRepository>()));
    expect(getIt<BackupRepository>(), same(getIt<BackupRepository>()));
    expect(getIt<BackupExchange>(), same(getIt<BackupExchange>()));
    expect(await getIt<JourneyRepository>().watch().first, isNull);
  });

  test('a downloaded plan is kept in the support folder, which Android never '
      'empties by itself', () async {
    final phone = Directory.systemTemp.createTempSync('diya_phone');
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
}
