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

  final StartJourney _startJourney;
  late final StreamSubscription<Plan> _planChanges;
  Plan? _plan;
  int _day = 1;
  bool _isSaving = false;
  bool _hasFailed = false;

  void earlier() => _choose(_day - 1);

  void later() => _choose(_day + 1);

  /// Saves the chosen day, unless that is already happening.
  Future<void> begin() async {
    if (_isSaving) return;
    _isSaving = true;
    _hasFailed = false;
    _show();
    if (await _startJourney(_day) is Err) {
      _isSaving = false;
      _hasFailed = true;
      _show();
    }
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
      ),
    );
  }

  @override
  Future<void> close() async {
    await _planChanges.cancel();
    await super.close();
  }
}
