import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:diya/features/journey/domain/target_rules.dart';
import 'package:diya/features/journey/presentation/cubits/lotus_state.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_watch.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Sits with one lamp of the open day.
class LotusCubit extends Cubit<LotusState> {
  new(
    this._plans,
    this._journey,
    this._sittings, {
    required this.day,
    required this.targetId,
  }) : super(const LotusLoading()) {
    _listen();
  }

  /// The lengths to choose from, in minutes.
  static const lengths = [15, 25, 45, 60, 90];
  static const _usualLength = 45;

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final SittingRepository _sittings;
  final int day;
  final String targetId;

  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;
  late SittingWatch _watch;

  Plan? _plan;
  JourneyProgress? _progress;
  List<Sitting>? _all;

  /// The lamp, once it is known. A new plan may take it away meanwhile.
  PlanTarget? _target;

  int? _chosen;
  bool _isSittingAgain = false;
  bool _isSaving = false;
  bool _hasFailed = false;
  int _failures = 0;

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! LotusFailed) return;
    _stopListening();
    _listen();
  }

  void choose(int minutes) {
    _chosen = minutes;
    _hasFailed = false;
    _show();
  }

  /// Offers a new sitting in place of the last one, which stays as it is.
  void sitAgain() {
    _isSittingAgain = true;
    _hasFailed = false;
    _show();
  }

  // Each of these returns whether it was saved, and does nothing while another
  // is being saved.

  Future<bool> begin() => switch (state) {
    LotusClosed(:final minutes) => _save(
      () => _sittings.begin(
        day: day,
        targetId: targetId,
        length: Duration(minutes: minutes),
      ),
    ),
    _ => Future.syncValue(false),
  };

  Future<bool> pause() => _save(_sittings.pause);

  Future<bool> goOn() =>
      _save(() => _sittings.goOn(day: day, targetId: targetId));

  Future<bool> light() => _save(
    () => saveLit(_journey, _target!, day: _plan!.day(day), isLit: true),
  );

  /// Whether every other lamp of the day is lit.
  bool get isLastUnlit =>
      _plan!.day(day).targets.every((t) => t.id == targetId || _isLit(t));

  Future<bool> _save(Future<void> Function() save) async {
    if (state is! LotusShown || _isSaving) return false;
    _isSaving = true;
    _hasFailed = false;
    _show();
    try {
      await save();
      // The buttons wait for the news, which replaces them.
      return true;
    } on Object catch (error, stackTrace) {
      _isSaving = false;
      _hasFailed = true;
      _failures++;
      if (!isClosed) addError(error, stackTrace);
      _show();
      return false;
    }
  }

  void _listen() {
    _planChanges = _plans.watch().listen((plan) {
      _plan = plan;
      _show();
    }, onError: _keepLast);
    _journeyChanges = _journey.watch().listen((progress) {
      if (progress == null) return;
      _progress = progress;
      _isSaving = false;
      _show();
    }, onError: _keepLast);
    _watch = SittingWatch(
      _sittings,
      onChange: (sittings) {
        _all = sittings;
        _isSaving = false;
        _show();
      },
      onError: _keepLast,
    );
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is LotusLoading) emit(const LotusFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    final sittings = _all;
    if (isClosed || state is LotusOver) return;
    if (plan == null || progress == null || sittings == null) return;
    final next = _stateOf(plan, progress, sittings);
    if (_hasFailed && next.runtimeType != state.runtimeType) {
      // What could not be saved is no longer there to be tried again.
      _hasFailed = false;
      return emit(_stateOf(plan, progress, sittings));
    }
    emit(next);
  }

  LotusState _stateOf(
    Plan plan,
    JourneyProgress progress,
    List<Sitting> sittings,
  ) {
    final now = clock.now();
    final status = statusOf(
      progress,
      totalDays: plan.days.length,
      today: AppDate.of(now),
    );
    if (!status.isOpen(day)) return const LotusOver();
    final target = _target = _targetIn(plan, day, targetId) ?? _target;
    if (target == null) return const LotusOver();

    final last = lastSitting(sittings, day: day, targetId: targetId);
    if (last != null && last.isRunningAt(now)) {
      _isSittingAgain = false;
      return LotusOpening(
        lamp: target.text,
        sitting: last,
        minutesLeft: last.minutesLeftAt(now),
        isSaving: _isSaving,
        hasFailed: _hasFailed,
        failures: _failures,
      );
    }
    if (last == null || _isSittingAgain) {
      return LotusClosed(
        lamp: target.text,
        minutes: _chosen ?? _lengthUsedLast(sittings),
        other: _other(plan, sittings, now),
        isSaving: _isSaving,
        hasFailed: _hasFailed,
        failures: _failures,
      );
    }
    if (last.isDoneAt(now)) {
      return LotusOpen(
        lamp: target.text,
        sitting: last,
        isLit: _isLit(target),
        isSaving: _isSaving,
        hasFailed: _hasFailed,
        failures: _failures,
      );
    }
    return LotusResting(
      lamp: target.text,
      sitting: last,
      minutesLeft: last.minutesLeftAt(now),
      other: _other(plan, sittings, now),
      isSaving: _isSaving,
      hasFailed: _hasFailed,
      failures: _failures,
    );
  }

  /// Another length can only come from a backup that was changed by hand.
  static int _lengthUsedLast(List<Sitting> sittings) {
    final last = sittings.lastOrNull?.length.inMinutes;
    return lengths.contains(last) ? last! : _usualLength;
  }

  static OtherLotus? _other(Plan plan, List<Sitting> sittings, DateTime now) {
    final running = runningSitting(sittings, now);
    if (running == null) return null;
    return (name: _targetIn(plan, running.day, running.targetId)?.text);
  }

  static PlanTarget? _targetIn(Plan plan, int day, String id) =>
      plan.day(day).targets.where((target) => target.id == id).firstOrNull;

  bool _isLit(PlanTarget target) => isTargetLit(
    target,
    day: _plan!.day(day),
    lit: _progress!.litTargets[day] ?? const {},
    read: _progress!.readItems[day] ?? const {},
  );

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
    _watch.close();
  }

  @override
  Future<void> close() async {
    if (isClosed) return;
    _stopListening();
    await super.close();
  }
}
