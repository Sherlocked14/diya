import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/target_rules.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/presentation/cubits/close_day_state.dart';
import 'package:diya/features/journey/presentation/cubits/closing_draft.dart';
import 'package:diya/features/journey/presentation/cubits/closing_drafts.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Closes the day that was open when its page was opened.
class CloseDayCubit extends Cubit<CloseDayState> {
  new(this._plans, this._journey, this._closeDay, this._drafts)
    : super(const CloseDayLoading()) {
    _listen();
  }

  static const _usualHours = 8;

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final CloseDay _closeDay;
  final ClosingDrafts _drafts;

  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;

  Plan? _plan;
  JourneyProgress? _progress;

  /// The day shown, once it is known.
  int? _day;

  bool _isSaving = false;
  bool _hasFailed = false;
  int _failures = 0;

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! CloseDayFailed) return;
    _stopListening();
    _listen();
  }

  void fewerHours() => _change(hoursBy: -1);

  void moreHours() => _change(hoursBy: 1);

  void lineChanged(String text) => _change(line: text);

  /// Closes the day unless that is already happening, and returns whether it is
  /// saved.
  Future<bool> confirm() async {
    final day = _day;
    final state = this.state;
    if (day == null || state is! CloseDayReady || _isSaving) return false;
    _isSaving = true;
    _hasFailed = false;
    _show();
    final result = await _closeDay(
      day: day,
      hours: state.hours,
      line: state.line,
    );
    // Even if the page has been left in the meantime.
    if (result is Ok) _drafts.forget(day);
    if (isClosed) return result is Ok;
    switch (result) {
      case Ok():
        emit(const CloseDayOver());
        return true;
      case Err():
        _isSaving = false;
        _hasFailed = true;
        _failures++;
        _show();
        return false;
    }
  }

  void _change({int hoursBy = 0, String? line}) {
    final day = _day;
    final state = this.state;
    if (day == null || state is! CloseDayReady) return;
    _drafts.keep(
      day,
      ClosingDraft(
        hours: (state.hours + hoursBy).clamp(0, CloseDay.maxHours),
        line: line ?? state.line,
      ),
    );
    _show();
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
    if (state is CloseDayLoading) emit(const CloseDayFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    if (isClosed || plan == null || progress == null) return;
    if (state is CloseDayOver) return;
    emit(_stateOf(plan, progress));
  }

  CloseDayState _stateOf(Plan plan, JourneyProgress progress) {
    final status = statusOf(
      progress,
      totalDays: plan.days.length,
      today: AppDate.of(clock.now()),
    );
    final number = _day ??= status.position;
    if (!status.isOpen(number)) return const CloseDayOver();

    final day = plan.day(number);
    final lit = progress.litTargets[number] ?? const {};
    final read = progress.readItems[number] ?? const {};
    // A day that was closed before brings back what was saved then.
    final log = progress.logs[number];
    final draft = _drafts.of(number);
    return CloseDayReady(
      title: day.title,
      unlit: day.targets
          .where((t) => !isTargetLit(t, day: day, lit: lit, read: read))
          .length,
      hours: draft?.hours ?? log?.hours ?? _usualHours,
      line: draft?.line ?? log?.line ?? '',
      isSaving: _isSaving,
      hasFailed: _hasFailed,
      failures: _failures,
    );
  }

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
  }

  @override
  Future<void> close() {
    _stopListening();
    return super.close();
  }
}
