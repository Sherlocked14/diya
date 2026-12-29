import 'dart:async';

import 'package:diya/core/result/result.dart';
import 'package:diya/core/saving/toggle_wishes.dart';
import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/target_rules.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the plan, the progress and the clock into what Today shows.
class TodayCubit extends Cubit<TodayState> {
  new(this._plans, this._journey, this._beginNextDay, this._moment)
    : super(const TodayLoading()) {
    _momentChanges = _moment.stream.listen((_) => _show());
    _listen();
  }

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final BeginNextDay _beginNextDay;
  final MomentCubit _moment;

  late final StreamSubscription<Moment> _momentChanges;
  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;

  Plan? _plan;
  JourneyProgress? _progress;
  bool _isBeginning = false;
  bool _hasBeginFailed = false;
  int _failures = 0;

  late final _wishes = ToggleWishes<_LampKey>(
    onSettled: _show,
    onError: _onSaveFailed,
  );

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! TodayFailed) return;
    _stopListening();
    _listen();
  }

  /// Flips what the owner last asked of [target], and returns whether that
  /// lights it. The screen changes once it is saved.
  bool toggleTarget(PlanTarget target) {
    final state = this.state;
    if (state is! TodayOpen) return false;
    final day = state.day;
    if (!day.targets.contains(target)) return false;
    return _wishes.flip(
      (day: day.number, target: target.id),
      isOn: () => _isLit(target, day),
      save: (isLit) => _save(day, target, isLit: isLit),
    );
  }

  /// Whether every target of the open day is lit, going by what the owner last
  /// asked of each.
  bool get isEachTargetLit => switch (state) {
    TodayOpen(:final day) => day.targets.every(
      (target) => _wishes.wished((
        day: day.number,
        target: target.id,
      ), saved: _isLit(target, day)),
    ),
    _ => false,
  };

  /// Opens the next day before its morning, while the last one rests.
  Future<void> beginNext() async {
    if (state is! TodayResting || _isBeginning) return;
    _isBeginning = true;
    _hasBeginFailed = false;
    _show();
    final result = await _beginNextDay();
    _isBeginning = false;
    _hasBeginFailed = result is Err && state is TodayResting;
    // After a success the button waits for the news, which replaces it.
    if (_hasBeginFailed) {
      _failures++;
      return _show();
    }
    // The morning may have come since the clock was last looked at.
    _moment.refresh();
  }

  void _listen() {
    _planChanges = _plans.watch().listen((plan) {
      _plan = plan;
      _wishes.forgetSaved();
      _show();
    }, onError: _keepLast);
    _journeyChanges = _journey.watch().listen(_remember, onError: _keepLast);
  }

  void _remember(JourneyProgress? progress) {
    if (progress == null) return;
    _progress = progress;
    _wishes.forgetSaved();
    _show();
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is TodayLoading) emit(const TodayFailed());
  }

  void _onSaveFailed(Object error, StackTrace stackTrace) {
    _failures++;
    addError(error, stackTrace);
  }

  Future<void> _save(PlanDay day, PlanTarget target, {required bool isLit}) {
    if (!target.followsReading) {
      return _journey.setLit(day.number, target.id, lit: isLit);
    }
    final items = {for (final item in day.reading) item.id};
    return _journey.setRead(day.number, items, read: isLit);
  }

  bool _isLit(PlanTarget target, PlanDay day) => isTargetLit(
    target,
    day: day,
    lit: _progress?.litTargets[day.number] ?? const {},
    read: _progress?.readItems[day.number] ?? const {},
  );

  void _show() {
    final plan = _plan;
    final progress = _progress;
    if (isClosed || plan == null || progress == null) return;
    final next = _stateOf(plan, progress);
    // A failure says nothing about the next time the journey rests.
    if (next is! TodayResting) _hasBeginFailed = false;
    emit(next);
  }

  TodayState _stateOf(Plan plan, JourneyProgress progress) {
    final status = statusOf(
      progress,
      totalDays: plan.days.length,
      today: _moment.state.today,
    );
    final planned = plan.day(status.position);
    final closed = progress.logs[status.position]?.snapshot ?? planned;

    if (status.isComplete) return TodayComplete(day: closed, status: status);
    if (status.isResting) {
      return TodayResting(
        day: closed,
        status: status,
        nextTitle: plan.day(status.position + 1).title,
        isBeginning: _isBeginning,
        hasFailed: _hasBeginFailed,
        failures: _failures,
      );
    }
    return TodayOpen(
      day: planned,
      lit: [for (final target in planned.targets) _isLit(target, planned)],
      status: status,
      // Nothing is said about a target that a new plan has taken away.
      hasFailed: planned.targets.any(
        (target) => _wishes.failed == (day: planned.number, target: target.id),
      ),
      failures: _failures,
    );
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

typedef _LampKey = ({int day, String target});
