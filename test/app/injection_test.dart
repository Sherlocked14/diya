import 'package:diya/app/injection.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/configure_offline.dart';
import '../helpers/database.dart';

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
    expect(await getIt<JourneyRepository>().watch().first, isNull);
  });
}
