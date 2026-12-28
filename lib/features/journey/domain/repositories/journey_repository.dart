import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';

abstract interface class JourneyRepository {
  /// The progress now, then after every change. Null before the start.
  Stream<JourneyProgress?> watch();

  /// Begins the journey, or does nothing if it has begun.
  Future<void> start({required int firstDay, required AppDate on});

  /// Lights a lamp or puts it out, unless [day] is closed.
  Future<void> setLit(int day, String targetId, {required bool lit});

  /// Ticks or unticks reading items, unless [day] is closed.
  Future<void> setRead(int day, Set<String> itemIds, {required bool read});

  /// Replaces the notes of [day], whether it is open or closed.
  Future<void> saveNote(int day, String text);

  /// Closes [day] and keeps a copy of it, or does nothing if it is closed.
  Future<void> close({
    required PlanDay day,
    required int hours,
    required String line,
    required AppDate on,
  });

  /// Opens [day] before its date comes.
  Future<void> beginEarly(int day);

  /// Opens a closed [day] again, keeping all that was recorded in it. Later
  /// days that were begun early wait for their date again.
  Future<void> reopen(int day);
}
