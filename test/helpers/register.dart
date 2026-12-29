import 'package:diya/app/injection.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/journey/presentation/cubits/closing_drafts.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/record/domain/repositories/backup_exchange.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';

import 'backup.dart';
import 'fake_goals_repository.dart';

/// Wires the app to the given repositories. Without [goals] there are none.
void registerWith({
  required PlanRepository plan,
  required JourneyRepository journey,
  GoalsRepository? goals,
}) => getIt
  ..registerSingleton(plan)
  ..registerSingleton(journey)
  ..registerSingleton<GoalsRepository>(
    goals ?? (FakeGoalsRepository()..deliver([])),
  )
  ..registerSingleton(StartJourney(journey))
  ..registerSingleton(CloseDay(plan, journey))
  ..registerSingleton(BeginNextDay(plan, journey))
  ..registerSingleton(ReopenDay(journey))
  ..registerSingleton(ClosingDrafts())
  ..registerSingleton<BackupRepository>(FakeBackupRepository())
  ..registerSingleton<BackupExchange>(FakeBackupExchange());
