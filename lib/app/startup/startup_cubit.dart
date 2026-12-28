import 'dart:async';

import 'package:diya/app/startup/journey_start.dart';
import 'package:diya/app/startup/startup_state.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One try at reading the plan and the journey. It never writes.
///
/// Another try needs a new cubit with new repositories, because a database that
/// failed to open never opens again.
class StartupCubit extends Cubit<StartupState> {
  new(PlanRepository plan, JourneyRepository journey, {bool isRetry = false})
    : super(
        isRetry
            ? const StartupFailed(isRetrying: true)
            : const StartupLoading(),
      ) {
    // Reading goes on after the limit, so a late answer still opens the app.
    _limit = Timer(_maxWait, _fail);
    _journeyStart = JourneyStart(
      journey,
      onFirstAnswer: _openIfRead,
      onError: _failWith,
    );
    _planChanges = plan.watch().listen((plan) {
      _plan = plan;
      _openIfRead();
    }, onError: _failWith);
    unawaited(plan.load().onError<Object>(_failWith));
  }

  static const _maxWait = Duration(seconds: 10);

  late final Timer _limit;
  late final JourneyStart _journeyStart;
  late final StreamSubscription<Plan> _planChanges;
  Plan? _plan;

  void _openIfRead() {
    final plan = _plan;
    final hasBegun = _journeyStart.hasBegun;
    if (plan == null || hasBegun == null) return;
    _limit.cancel();
    unawaited(_planChanges.cancel());
    emit(StartupReady(hasBegun: hasBegun, totalDays: plan.days.length));
  }

  void _failWith(Object error, StackTrace stackTrace) {
    if (isClosed) return;
    addError(error, stackTrace);
    _fail();
  }

  void _fail() {
    _limit.cancel();
    emit(const StartupFailed(isRetrying: false));
  }

  @override
  Future<void> close() {
    _limit.cancel();
    unawaited(_planChanges.cancel());
    _journeyStart.dispose();
    return super.close();
  }
}
