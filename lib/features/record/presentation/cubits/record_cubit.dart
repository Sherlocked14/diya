import 'dart:async';

import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/record/presentation/cubits/record_entry.dart';
import 'package:diya/features/record/presentation/cubits/record_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the plan, the progress and the clock into the diary of closed days.
class RecordCubit extends Cubit<RecordState> {
  new(this._plans, this._journey, this._moment) : super(const RecordLoading()) {
    _momentChanges = _moment.stream.listen((_) => _show());
    _listen();
  }

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final MomentCubit _moment;

  late final StreamSubscription<Moment> _momentChanges;
  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;

  Plan? _plan;
  JourneyProgress? _progress;

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! RecordFailed) return;
    _stopListening();
    _listen();
  }

  void _listen() {
    _planChanges = _plans.watch().listen((plan) {
      _plan = plan;
      _show();
    }, onError: _keepLast);
    _journeyChanges = _journey.watch().listen((progress) {
      if (progress == null) return;
      _progress = progress;
      _show();
    }, onError: _keepLast);
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is RecordLoading) emit(const RecordFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    if (isClosed || plan == null || progress == null) return;
    emit(
      RecordReady(
        entries: _entriesOf(plan, progress),
        status: statusOf(
          progress,
          totalDays: plan.days.length,
          today: _moment.state.today,
        ),
      ),
    );
  }

  static List<RecordEntry> _entriesOf(Plan plan, JourneyProgress progress) {
    final titles = {for (final day in plan.days) day.number: day.title};
    return [
      for (final log in progress.logs.values)
        if (log.closedOn != null)
          RecordEntry(
            day: log.day,
            title: log.snapshot?.title ?? titles[log.day] ?? 'Day ${log.day}',
            hours: log.hours,
            line: log.line,
          ),
    ]..sort((a, b) => b.day.compareTo(a.day));
  }

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
  }

  @override
  Future<void> close() {
    unawaited(_momentChanges.cancel());
    _stopListening();
    return super.close();
  }
}
