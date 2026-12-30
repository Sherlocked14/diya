import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/bell/bell_impl.dart';
import 'package:diya/core/database/app_database.dart';
import 'package:diya/core/screen/screen_awake.dart';
import 'package:diya/core/screen/screen_awake_impl.dart';
import 'package:diya/features/goals/data/datasources/goals_local_data_source.dart';
import 'package:diya/features/goals/data/repositories/goals_repository_impl.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/data/datasources/journey_local_data_source.dart';
import 'package:diya/features/journey/data/datasources/sitting_local_data_source.dart';
import 'package:diya/features/journey/data/repositories/journey_repository_impl.dart';
import 'package:diya/features/journey/data/repositories/sitting_repository_impl.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/journey/presentation/cubits/closing_drafts.dart';
import 'package:diya/features/plan/data/datasources/plan_asset_source.dart';
import 'package:diya/features/plan/data/datasources/plan_file_cache.dart';
import 'package:diya/features/plan/data/datasources/plan_remote_source.dart';
import 'package:diya/features/plan/data/plan_day_codec_impl.dart';
import 'package:diya/features/plan/data/repositories/plan_repository_impl.dart';
import 'package:diya/features/plan/domain/plan_day_codec.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/record/data/backup_exchange_impl.dart';
import 'package:diya/features/record/data/backup_repository_impl.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

final GetIt getIt = GetIt.instance;

/// Registers every implementation. No other file names one.
///
/// Each is created when first asked for, so starting the app opens nothing.
///
/// Tests replace what a phone provides: [openDatabase], [assets], the network
/// that [createDio] reaches, the [cacheFolder] for a downloaded plan, the
/// [temporaryFolder] for a backup, and what [createExchange] shares it with.
Future<void> configureDependencies({
  QueryExecutor Function() openDatabase = _openOnPhone,
  AssetBundle? assets,
  Dio Function() createDio = Dio.new,
  Future<Directory> Function() cacheFolder = getApplicationSupportDirectory,
  Future<Directory> Function() temporaryFolder = getTemporaryDirectory,
  BackupExchange Function() createExchange = BackupExchangeImpl.new,
}) async {
  getIt
    ..registerLazySingleton<AppDatabase>(
      () => AppDatabase(openDatabase()),
      dispose: (db) => unawaited(_close(db)),
    )
    ..registerLazySingleton<PlanDayCodec>(PlanDayCodecImpl.new)
    ..registerLazySingleton<PlanRepository>(
      () => PlanRepositoryImpl(
        PlanAssetSource(assets ?? rootBundle),
        PlanFileCache(cacheFolder),
        PlanRemoteSource(createDio),
      ),
    )
    ..registerLazySingleton<JourneyRepository>(
      () => JourneyRepositoryImpl(JourneyLocalDataSource(getIt()), getIt()),
    )
    ..registerLazySingleton<SittingRepository>(
      () => SittingRepositoryImpl(SittingLocalDataSource(getIt())),
    )
    ..registerLazySingleton(() => StartJourney(getIt()))
    ..registerLazySingleton(() => CloseDay(getIt(), getIt()))
    ..registerLazySingleton(() => BeginNextDay(getIt(), getIt()))
    ..registerLazySingleton(() => ReopenDay(getIt()))
    ..registerLazySingleton(ClosingDrafts.new)
    ..registerLazySingleton<GoalsRepository>(
      () => GoalsRepositoryImpl(GoalsLocalDataSource(getIt())),
    )
    ..registerLazySingleton<BackupRepository>(
      () => BackupRepositoryImpl(getIt(), temporaryFolder),
    )
    ..registerLazySingleton<BackupExchange>(createExchange)
    ..registerLazySingleton<ScreenAwake>(ScreenAwakeImpl.new)
    ..registerLazySingleton<Bell>(BellImpl.new);
}

/// Forgets every object made so far, so that a new try holds nothing from the
/// one that failed. The old database is left to close in its own time.
void renewDependencies() => unawaited(getIt.resetLazySingletons());

/// Forgets every object like [renewDependencies], but first lets what is being
/// saved finish and closes the database. Nothing from before can write after
/// that. Throws if saving does not end.
Future<void> retireDependencies() async {
  try {
    await _finish(getIt()).timeout(const Duration(seconds: 10));
  } finally {
    renewDependencies();
  }
}

Future<void> _finish(AppDatabase db) async {
  // The database answers in turn, so what was sent before this is done.
  await db.customSelect('SELECT 1').get();
  await db.close();
}

Future<void> _close(AppDatabase db) async {
  try {
    await db.close();
  } on Object {
    // A database that never opened cannot be closed, and has nothing to lose.
  }
}

QueryExecutor _openOnPhone() => driftDatabase(name: 'diya');
