import 'dart:async';

import 'package:diya/app/startup/startup_state.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Waits for the plan and the journey to be read once. It never writes.
class StartupCubit extends Cubit<StartupState> {
  new(this._plan, this._journey) : super(const StartupLoading()) {
    _load();
  }

  static const _limit = Duration(seconds: 10);

  final PlanRepository _plan;
  final JourneyRepository _journey;
  final _reading = <StreamSubscription<Object?>>[];
  Timer? _timer;
  int? _totalDays;
  bool _hasReadJourney = false;

  void retry() {
    if (state != const StartupFailed(isRetrying: false)) return;
    emit(const StartupFailed(isRetrying: true));
    _load();
  }

  void _load() {
    _stop();
    // Reading goes on after the limit, so a late answer still opens the app.
    _timer = Timer(_limit, _fail);
    _reading
      ..add(
        _plan.watch().listen((plan) {
          _totalDays = plan.days.length;
          _openIfRead();
        }, onError: _failWith),
      )
      ..add(
        // Null is an answer too: the journey has not begun.
        _journey.watch().listen((_) {
          _hasReadJourney = true;
          _openIfRead();
        }, onError: _failWith),
      )
      ..add(_plan.load().asStream().listen((_) {}, onError: _failWith));
  }

  void _openIfRead() {
    final totalDays = _totalDays;
    if (totalDays == null || !_hasReadJourney) return;
    _stop();
    emit(StartupReady(totalDays: totalDays));
  }

  void _failWith(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    _fail();
  }

  void _fail() {
    _timer?.cancel();
    emit(const StartupFailed(isRetrying: false));
  }

  void _stop() {
    _timer?.cancel();
    for (final reading in _reading) {
      unawaited(reading.cancel());
    }
    _reading.clear();
  }

  @override
  Future<void> close() {
    _stop();
    return super.close();
  }
}
