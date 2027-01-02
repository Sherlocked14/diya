import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/features/journey/domain/entities/journey_progress.dart';
import 'package:diya/features/journey/domain/entities/lotus.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/lotus_rules.dart';
import 'package:diya/features/journey/domain/repositories/journey_repository.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:diya/features/journey/presentation/cubits/pond_state.dart';
import 'package:diya/features/journey/presentation/cubits/sitting_watch.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Gathers every lotus by its day, with the names of the lamps.
class PondCubit extends Cubit<PondState> {
  new(this._plans, this._journey, this._sittings) : super(const PondLoading()) {
    _listen();
  }

  final PlanRepository _plans;
  final JourneyRepository _journey;
  final SittingRepository _sittings;

  late StreamSubscription<Plan> _planChanges;
  late StreamSubscription<JourneyProgress?> _journeyChanges;
  late SittingWatch _watch;

  Plan? _plan;
  JourneyProgress? _progress;
  List<Sitting>? _all;

  /// Reads everything again, if it could not be read at first.
  void retry() {
    if (state is! PondFailed) return;
    _stopListening();
    _listen();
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
    _watch = SittingWatch(
      _sittings,
      onChange: (sittings) {
        _all = sittings;
        _show();
      },
      onError: _keepLast,
    );
  }

  void _keepLast(Object error, StackTrace stackTrace) {
    addError(error, stackTrace);
    if (state is PondLoading) emit(const PondFailed());
  }

  void _show() {
    final plan = _plan;
    final progress = _progress;
    final sittings = _all;
    if (isClosed) return;
    if (plan == null || progress == null || sittings == null) return;
    final now = clock.now();
    final byDay = <int, List<Lotus>>{};
    for (final lotus in lotusesOf(sittings, now)) {
      byDay.putIfAbsent(lotus.day, () => []).add(lotus);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    emit(
      PondReady([
        for (final day in days)
          _dayOf(
            day,
            byDay[day]!,
            minutes: timeKept(sittings, day: day, now: now).inMinutes,
            // The day as it was when closed comes first, as in the diary.
            known: [
              ?progress.logs[day]?.snapshot,
              ...plan.days.where((planned) => planned.number == day),
            ],
          ),
      ]),
    );
  }

  static PondDay _dayOf(
    int day,
    List<Lotus> lotuses, {
    required int minutes,
    required List<PlanDay> known,
  }) {
    final targets = known.expand((day) => day.targets);
    return PondDay(
      day: day,
      title: known.firstOrNull?.title,
      minutes: minutes,
      lotuses: [
        for (final lotus in lotuses)
          PondLotus(
            lotus: lotus,
            lamp: targets
                .where((target) => target.id == lotus.targetId)
                .firstOrNull
                ?.text,
          ),
      ],
    );
  }

  void _stopListening() {
    unawaited(_planChanges.cancel());
    unawaited(_journeyChanges.cancel());
    _watch.close();
  }

  @override
  Future<void> close() {
    if (!isClosed) _stopListening();
    return super.close();
  }
}
