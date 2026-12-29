import 'dart:async';

import 'package:diya/core/saving/toggle_wishes.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/core/time/moment.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/goals/domain/entities/goal.dart';
import 'package:diya/features/goals/domain/entities/goal_repeat.dart';
import 'package:diya/features/goals/domain/repositories/goals_repository.dart';
import 'package:diya/features/goals/presentation/cubits/goals_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Joins the goals and the clock into what Goals shows.
class GoalsCubit extends Cubit<GoalsState> {
  new(this._repository, this._moment) : super(const GoalsLoading()) {
    _momentChanges = _moment.stream.listen(_onMoment);
    // An app out of sight may never come back. Android hides an app before it
    // pauses it.
    _lifecycle = AppLifecycleListener(onHide: _writeRemoval);
    _listen();
  }

  static const _undoTime = Duration(seconds: 4);

  /// Reaching Undo takes longer when the screen is read out.
  static const _undoTimeWithReader = Duration(seconds: 10);

  final GoalsRepository _repository;
  final MomentCubit _moment;

  late final StreamSubscription<Moment> _momentChanges;
  late final AppLifecycleListener _lifecycle;
  late StreamSubscription<List<Goal>> _changes;

  List<Goal>? _goals;
  bool _isAdding = false;

  /// The removal that can still be undone.
  _GoalOnDate? _removal;
  Timer? _untilWritten;

  /// Goals removed on the screen that the saved ones may still contain.
  final Set<int> _hidden = {};

  /// Whether a tick or a new goal was not saved.
  bool _hasSaveFailed = false;
  bool _hasRemovalFailed = false;
  int _failures = 0;

  late final _wishes = ToggleWishes<_GoalOnDate>(
    onSettled: _show,
    onError: addError,
  );

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! GoalsFailed) return;
    unawaited(_changes.cancel());
    _listen();
  }

  /// Flips what the owner last asked of the goal [id] for the date [on], and
  /// returns whether that ticks it. The screen changes once it is saved.
  bool toggle(int id, {required AppDate on}) {
    if (!_isShown(id)) return false;
    return _wishes.flip(
      (id: id, on: on),
      isOn: () =>
          _goals!.any((goal) => goal.id == id && goal.tickedOn.contains(on)),
      save: (isTicked) =>
          _save(() => _repository.setTicked(id, on, ticked: isTicked)),
    );
  }

  /// Adds a goal unless [text] is empty or another is being added, and returns
  /// whether it was saved.
  Future<bool> add(String text, GoalRepeat repeat) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isAdding) return false;
    _isAdding = true;
    try {
      await _save(() => _repository.add(trimmed, repeat, _moment.state.today));
      return true;
    } on Object catch (error, stackTrace) {
      addError(error, stackTrace);
      return false;
    } finally {
      _isAdding = false;
      _show();
    }
  }

  /// Hides the goal [id], and returns whether it was there. It is written only
  /// when the time for [undoRemoval] is over.
  bool remove(int id, {bool hasScreenReader = false}) {
    if (!_isShown(id)) return false;
    _writeRemoval();
    _removal = (id: id, on: _moment.state.today);
    _hidden.add(id);
    _untilWritten = Timer(
      hasScreenReader ? _undoTimeWithReader : _undoTime,
      _writeRemoval,
    );
    _show();
    return true;
  }

  /// Brings back the goal that was just removed.
  void undoRemoval() {
    _untilWritten?.cancel();
    _hidden.remove(_removal?.id);
    _removal = null;
    _show();
  }

  void _writeRemoval() {
    _untilWritten?.cancel();
    final removal = _removal;
    if (removal == null) return;
    _removal = null;
    unawaited(_write(removal));
    _show();
  }

  Future<void> _write(_GoalOnDate removal) async {
    try {
      await _save(
        () => _repository.remove(removal.id, removal.on),
        isRemoval: true,
      );
      // It stays hidden until the news arrives, or it would flash back.
    } on Object catch (error, stackTrace) {
      _hidden.remove(removal.id);
      addError(error, stackTrace);
    }
    _show();
  }

  /// Runs [save] and remembers whether it failed, for one message about them
  /// all. A save that was already under way says nothing about a later failure,
  /// and a removal, which writes itself, nothing about a failed tick or goal.
  Future<void> _save(
    Future<void> Function() save, {
    bool isRemoval = false,
  }) async {
    final failuresBefore = _failures;
    try {
      await save();
      if (_failures != failuresBefore) return;
      _hasRemovalFailed = false;
      if (!isRemoval) _hasSaveFailed = false;
    } on Object {
      _failures++;
      if (isRemoval) {
        _hasRemovalFailed = true;
      } else {
        _hasSaveFailed = true;
      }
      rethrow;
    }
  }

  bool _isShown(int id) => switch (state) {
    GoalsReady(:final goals) => goals.any((goal) => goal.id == id),
    _ => false,
  };

  void _listen() {
    _changes = _repository.watch().listen((goals) {
      _goals = goals;
      _hidden.removeWhere(
        (id) => id != _removal?.id && !goals.any((goal) => goal.id == id),
      );
      _wishes.forgetSaved();
      _show();
    }, onError: _keepLast);
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is GoalsLoading) emit(const GoalsFailed());
  }

  void _onMoment(Moment moment) {
    // What failed yesterday cannot be tried again today.
    if (state case GoalsReady(:final today) when today != moment.today) {
      _hasSaveFailed = false;
      _hasRemovalFailed = false;
    }
    _show();
  }

  void _show() {
    final goals = _goals;
    if (isClosed || goals == null) return;
    final today = _moment.state.today;
    emit(
      GoalsReady(
        goals: [
          for (final goal in goals)
            if (goal.isVisibleOn(today) && !_hidden.contains(goal.id)) goal,
        ],
        today: today,
        removed: _removal?.id,
        hasFailed: _hasSaveFailed || _hasRemovalFailed,
        failures: _failures,
      ),
    );
  }

  @override
  Future<void> close() async {
    if (isClosed) return;
    // Not waited for: it goes on after the page has gone.
    _writeRemoval();
    _lifecycle.dispose();
    unawaited(_momentChanges.cancel());
    unawaited(_changes.cancel());
    await super.close();
  }
}

typedef _GoalOnDate = ({int id, AppDate on});
