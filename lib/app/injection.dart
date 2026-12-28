import 'package:diya/core/database/app_database.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/plan/data/repositories/plan_repository_impl.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

final GetIt getIt = GetIt.instance;

/// Registers every implementation. No other file names one.
///
/// Each is created when first asked for, so starting the app opens nothing.
Future<void> configureDependencies() async {
  getIt
    ..registerLazySingleton<AppDatabase>(
      () => AppDatabase(driftDatabase(name: 'diya')),
      dispose: (db) => db.close(),
    )
    ..registerLazySingleton<PlanDayCodec>(PlanDayCodecImpl.new)
    ..registerLazySingleton<PlanRepository>(
      () => PlanRepositoryImpl(PlanAssetSource(rootBundle)),
    )
    ..registerLazySingleton<JourneyRepository>(
      () => JourneyRepositoryImpl(JourneyLocalDataSource(getIt()), getIt()),
    )
    ..registerLazySingleton(() => StartJourney(getIt()))
    ..registerLazySingleton<GoalsRepository>(
      () => GoalsRepositoryImpl(GoalsLocalDataSource(getIt())),
    );
}
