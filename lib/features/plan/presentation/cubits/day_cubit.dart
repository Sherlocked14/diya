import 'dart:async';

import 'package:diya/core/result/result.dart';
import 'package:diya/core/saving/text_saver.dart';
import 'package:diya/core/saving/toggle_wishes.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/features/plan/presentation/cubits/day_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the plan and the progress into one day, for its page and its verse.
class DayCubit extends Cubit<DayState> {
  new(this._plans, this._journey, this._reopenDay, this.number)
    : super(const DayLoading()) {
    _listen();
  }

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final ReopenDay _reopenDay;

  /// The day of the plan that is shown.
  final int number;

  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;

  Plan? _plan;
  JourneyProgress? _progress;
  bool _isReopening = false;
  bool _hasReopenFailed = false;
  int _failures = 0;

  late final _wishes = ToggleWishes<String>(
    onSettled: _show,
    onError: _onSaveFailed,
  );

  /// Made from the first progress, so nothing typed can replace a note that has
  /// not been seen.
  TextSaver? _note;

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! DayFailed) return;
    _stopListening();
    _listen();
  }

  /// Flips what the owner last asked of the reading item [itemId], and returns
  /// whether that ticks it. The screen changes once it is saved.
  bool toggleRead(String itemId) {
    final state = this.state;
    if (state is! DayReady || state.isClosed) return false;
    if (!state.day.reading.any((item) => item.id == itemId)) return false;
    return _wishes.flip(
      itemId,
      isOn: () => _progress?.readItems[number]?.contains(itemId) ?? false,
      save: (isRead) =>
          _save(() => _journey.setRead(number, {itemId}, read: isRead)),
    );
  }

  /// Saves the note as [text] once typing pauses.
  void noteChanged(String text) => _note?.changed(text);

  /// Saves the note at once, if it has changed.
  Future<void> flush() => _note?.flush() ?? Future.value();

  /// Opens the day again, and returns whether that worked. The note is saved
  /// first, because the page is left afterwards.
  Future<bool> reopen() async {
    final state = this.state;
    if (state is! DayReady || !state.canReopen || _isReopening) return false;
    _isReopening = true;
    _hasReopenFailed = false;
    _show();
    await flush();
    final isNoteSafe = !(_note?.hasFailed ?? false);
    if (isNoteSafe && await _reopenDay(number) is Ok) return true;
    _isReopening = false;
    _hasReopenFailed = isNoteSafe;
    // A note that is not safe was counted when it failed.
    if (isNoteSafe) _failures++;
    _show();
    return false;
  }

  /// Runs [save], after which an earlier failure to reopen is no longer told.
  /// It would look as if this had failed. A save that was already under way
  /// says nothing about it.
  Future<void> _save(Future<void> Function() save) async {
    final hadFailed = _hasReopenFailed;
    await save();
    if (hadFailed) _hasReopenFailed = false;
  }

  void _onSaveFailed(Object error, StackTrace stackTrace) {
    _failures++;
    addError(error, stackTrace);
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
    _note ??= TextSaver(
      saved: progress.notes[number] ?? '',
      save: (text) => _save(() => _journey.saveNote(number, text)),
      onSettled: _show,
      onError: _onSaveFailed,
    );
    _wishes.forgetSaved();
    _show();
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is DayLoading) emit(const DayFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    if (isClosed || plan == null || progress == null) return;
    emit(_stateOf(plan, progress));
  }

  DayReady _stateOf(Plan plan, JourneyProgress progress) {
    final log = progress.logs[number];
    final day = log?.snapshot ?? plan.day(number);
    // Nothing was recorded for these, but the owner said they were finished.
    final isBeforeApp = number < progress.firstDay;
    final read = progress.readItems[number] ?? const {};
    return DayReady(
      day: day,
      read: {
        for (final item in day.reading)
          if (isBeforeApp || read.contains(item.id)) item.id,
      },
      note: progress.notes[number] ?? '',
      isClosed: isBeforeApp || log?.closedOn != null,
      canReopen: canReopen(number, progress),
      isReopening: _isReopening,
      hasFailed:
          _hasReopenFailed ||
          // Nothing is said about an item that a new plan has taken away.
          day.reading.any((item) => item.id == _wishes.failed) ||
          (_note?.hasFailed ?? false),
      failures: _failures,
    );
  }

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
  }

  @override
  Future<void> close() {
    // Not waited for: it goes on after the page has gone.
    unawaited(flush());
    _stopListening();
    return super.close();
  }
}
