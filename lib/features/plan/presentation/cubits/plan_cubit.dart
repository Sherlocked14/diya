import 'dart:async';

import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row.dart';
import 'package:diya/features/plan/presentation/cubits/plan_row_kind.dart';
import 'package:diya/features/plan/presentation/cubits/plan_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the plan, the progress and the clock into the list of every day.
class PlanCubit extends Cubit<PlanState> {
  new(this._plans, this._journey, this._moment) : super(const PlanLoading()) {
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
    if (state is! PlanFailed) return;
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
    if (state is PlanLoading) emit(const PlanFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    if (isClosed || plan == null || progress == null) return;
    final today = _moment.state.today;
    final status = statusOf(
      progress,
      totalDays: plan.days.length,
      today: today,
    );
    emit(
      PlanReady(
        phases: [...plan.phases]..sort((a, b) => a.from.compareTo(b.from)),
        rows: [
          for (final day in plan.days) _rowOf(day, progress, status, today),
        ],
        status: status,
      ),
    );
  }

  static PlanRow _rowOf(
    PlanDay planned,
    JourneyProgress progress,
    JourneyStatus status,
    AppDate today,
  ) {
    final number = planned.number;
    if (status.isOpen(number)) return _planned(planned, PlanRowKind.open);
    if (number > status.position) {
      return _planned(
        planned,
        PlanRowKind.upcoming,
        // Counted from the open day. While resting, the next one is tomorrow.
        expected: today.addDays(number - status.position),
      );
    }
    final log = progress.logs[number];
    final closed = log?.snapshot ?? planned;
    return PlanRow(
      number: number,
      title: closed.title,
      isMilestone: closed.isMilestone,
      kind: PlanRowKind.closed,
      unlit: [
        // Without the saved copy, nobody knows what the lamps stood for.
        if (log case DayLog(:final snapshot?, :final unlit))
          for (final target in snapshot.targets)
            if (unlit.contains(target.id)) target.text,
      ],
    );
  }

  static PlanRow _planned(PlanDay day, PlanRowKind kind, {AppDate? expected}) =>
      PlanRow(
        number: day.number,
        title: day.title,
        isMilestone: day.isMilestone,
        kind: kind,
        expected: expected,
      );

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
