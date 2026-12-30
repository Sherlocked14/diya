import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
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
  new(this._plans, this._journey, this._sittings, this._closeDay, this._drafts)
    : super(const CloseDayLoading()) {
    _listen();
  }

  /// For a day without a sitting.
  static const _usualHours = 8;

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final SittingRepository _sittings;
  final CloseDay _closeDay;
  final ClosingDrafts _drafts;

  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;
  late StreamSubscription<List<Sitting>> _sittingChanges;

  Plan? _plan;
  JourneyProgress? _progress;

  /// The first that came. Later ones are left for the next visit, because the
  /// hours must not change under the owner's finger.
  List<Sitting>? _all;
  int? _minutesSat;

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

  void fewerHours() => _changeHours(-1);

  void moreHours() => _changeHours(1);

  /// Leaves the hours open, so that they still follow the time sat.
  void lineChanged(String text) => _keepDraft(
    (state) => ClosingDraft(hours: _drafts.of(_day!)?.hours, line: text),
  );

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

  void _changeHours(int by) => _keepDraft(
    (state) => ClosingDraft(
      hours: (state.hours + by).clamp(0, CloseDay.maxHours),
      line: state.line,
    ),
  );

  void _keepDraft(ClosingDraft Function(CloseDayReady state) change) {
    final day = _day;
    final state = this.state;
    if (day == null || state is! CloseDayReady) return;
    _drafts.keep(day, change(state));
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
    _sittingChanges = _sittings.watch().listen(
      _keepFirst,
      onError: (Object error, StackTrace stackTrace) {
        addError(error, stackTrace);
        // The day can be closed without them.
        _keepFirst(const []);
      },
    );
  }

  void _keepFirst(List<Sitting> sittings) {
    if (_all != null) return;
    _all = sittings;
    _show();
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is CloseDayLoading) emit(const CloseDayFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    final sittings = _all;
    if (isClosed || state is CloseDayOver) return;
    if (plan == null || progress == null || sittings == null) return;
    emit(_stateOf(plan, progress, sittings));
  }

  CloseDayState _stateOf(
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
    final number = _day ??= status.position;
    if (!status.isOpen(number)) return const CloseDayOver();

    final minutesSat = _minutesSat ??= timeKept(
      sittings,
      day: number,
      now: now,
    ).inMinutes;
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
      minutesSat: minutesSat,
      hours: draft?.hours ?? log?.hours ?? _suggestedHours(minutesSat),
      line: draft?.line ?? log?.line ?? '',
      isSaving: _isSaving,
      hasFailed: _hasFailed,
      failures: _failures,
    );
  }

  static int _suggestedHours(int minutesSat) =>
      minutesSat == 0 ? _usualHours : hoursOf(Duration(minutes: minutesSat));

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
    unawaited(_sittingChanges.cancel());
  }

  @override
  Future<void> close() {
    _stopListening();
    return super.close();
  }
}
