import 'dart:async';

import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/target_rules.dart';
import 'package:diya/features/journey/presentation/cubits/today_state.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the plan, the progress and the clock into what Today shows.
class TodayCubit extends Cubit<TodayState> {
  new(this._plans, this._journey, this._moment) : super(const TodayLoading()) {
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

  /// What the owner last asked of each lamp, until the saved values show it.
  final Map<_LampKey, _Wish> _wishes = {};

  /// The day whose last save failed.
  int? _failedDay;

  int _failures = 0;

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
    final place = state.day.targets.indexOf(target);
    if (place < 0) return false;

    final key = (day: state.day.number, target: target.id);
    final wish = _Wish(lit: !(_wishes[key]?.lit ?? state.lit[place]));
    _wishes[key] = wish;
    unawaited(_save(wish, key, state.day, target));
    return wish.lit;
  }

  /// Opens the next day before its morning, while the last one rests.
  ///
  /// Throws if that cannot be saved.
  Future<void> beginNext() async {
    if (state case TodayResting(:final status)) {
      await _journey.beginEarly(status.position + 1);
    }
  }

  void _listen() {
    _planChanges = _plans.watch().listen((plan) {
      _plan = plan;
      _forgetSaved();
      _show();
    }, onError: _keepLast);
    _journeyChanges = _journey.watch().listen(_remember, onError: _keepLast);
  }

  void _remember(JourneyProgress? progress) {
    if (progress == null) return;
    _progress = progress;
    _forgetSaved();
    _show();
  }

  void _forgetSaved() => _wishes.removeWhere((_, wish) => wish.isSaved);

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is TodayLoading) emit(const TodayFailed());
  }

  Future<void> _save(
    _Wish wish,
    _LampKey key,
    PlanDay day,
    PlanTarget target,
  ) async {
    final failuresBefore = _failures;
    try {
      if (target.followsReading) {
        final items = {for (final item in day.reading) item.id};
        await _journey.setRead(day.number, items, read: wish.lit);
      } else {
        await _journey.setLit(day.number, target.id, lit: wish.lit);
      }
      wish.isSaved = true;
      // A save that was already under way says nothing about a later failure.
      if (_failures == failuresBefore) _failedDay = null;
      // Two taps can leave everything as it was, and then no news follows. A
      // wish left behind would turn the next tap around.
      if (_isLit(target, day) == wish.lit) _forget(key, wish);
    } on Object catch (error, stackTrace) {
      _failures++;
      _failedDay = day.number;
      _forget(key, wish);
      addError(error, stackTrace);
    }
    _show();
  }

  /// Forgets [wish] unless a later tap has replaced it.
  void _forget(_LampKey key, _Wish wish) {
    if (_wishes[key] == wish) _wishes.remove(key);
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
    emit(_stateOf(plan, progress));
  }

  TodayState _stateOf(Plan plan, JourneyProgress progress) {
    final status = evaluateJourney(
      startedOn: progress.startedOn,
      firstDay: progress.firstDay,
      totalDays: plan.days.length,
      closedOn: {
        for (final log in progress.logs.values) log.day: ?log.closedOn,
      },
      begunEarly: progress.begunEarly,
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
      );
    }
    return TodayOpen(
      day: planned,
      lit: [for (final target in planned.targets) _isLit(target, planned)],
      status: status,
      hasFailed: _failedDay == planned.number,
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

/// One tap on a lamp.
class _Wish {
  new({required this.lit});

  final bool lit;
  bool isSaved = false;
}
