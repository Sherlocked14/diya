import 'dart:async';

import 'package:diya/core/result/result.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:diya/features/journey/presentation/cubits/start_state.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class StartCubit extends Cubit<StartState> {
  new(PlanRepository plan, this._startJourney) : super(const StartLoading()) {
    _planChanges = plan.watch().listen((plan) {
      _plan = plan;
      _show();
    }, onError: addError);
  }

  static const _maxWait = Duration(seconds: 10);

  final StartJourney _startJourney;
  late final StreamSubscription<Plan> _planChanges;
  Plan? _plan;
  Timer? _limit;
  int _tries = 0;
  int _day = 1;
  bool _isSaving = false;
  bool _hasFailed = false;
  int _failures = 0;

  void earlier() => _choose(_day - 1);

  void later() => _choose(_day + 1);

  /// Saves the chosen day unless that is already happening, and returns whether
  /// that worked.
  Future<bool> begin() async {
    if (_isSaving) return false;
    _isSaving = true;
    _hasFailed = false;
    _show();
    // Runs until the app moves on, which is the only sign that all went well.
    _limit = Timer(_maxWait, _allowAnother);
    final thisTry = ++_tries;
    final result = await _startJourney(_day);
    // An old try that fails late says nothing about the one after it.
    if (result is Err && thisTry == _tries) _allowAnother();
    return result is Ok;
  }

  void _allowAnother() {
    _limit?.cancel();
    _isSaving = false;
    _hasFailed = true;
    _failures++;
    _show();
  }

  void _choose(int day) {
    final plan = _plan;
    if (_isSaving || plan == null) return;
    _day = day.clamp(1, plan.days.length);
    _show();
  }

  void _show() {
    final plan = _plan;
    if (isClosed || plan == null) return;
    emit(
      StartChoosing(
        day: plan.day(_day),
        lastDay: plan.days.length,
        isSaving: _isSaving,
        hasFailed: _hasFailed,
        failures: _failures,
      ),
    );
  }

  @override
  Future<void> close() async {
    _limit?.cancel();
    await _planChanges.cancel();
    await super.close();
  }
}
