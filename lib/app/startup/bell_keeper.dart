import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:diya/shared/wording/counted.dart';

/// Keeps the bell in step with the sitting that is stored, so that nothing else
/// has to set or cancel it.
class BellKeeper {
  new(SittingRepository sittings, PlanRepository plans, this._bell) {
    _sittingChanges = sittings.watch().listen((all) {
      _sittings = all;
      _keep();
    }, onError: _leaveIt);
    _planChanges = plans.watch().listen((plan) {
      _plan = plan;
      _keep();
    }, onError: _leaveIt);
  }

  final Bell _bell;

  late final StreamSubscription<List<Sitting>> _sittingChanges;
  late final StreamSubscription<Plan> _planChanges;

  List<Sitting>? _sittings;
  Plan? _plan;

  /// What the phone was told last. Null before that.
  ({Sitting? sitting, String? lamp})? _told;

  void _keep() {
    final sittings = _sittings;
    final plan = _plan;
    if (sittings == null || plan == null) return;

    final sitting = sittings.where((one) => one.stoppedAt == null).firstOrNull;
    // It has rung, and the owner may not have seen it yet.
    if (sitting != null && !sitting.isRunningAt(clock.now())) return;

    final lamp = sitting == null ? null : _lampOf(sitting, plan);
    final next = (sitting: sitting, lamp: lamp);
    if (next == _told) return;
    _told = next;
    if (sitting == null) return _bell.cancel();

    final minutes = counted(sitting.length.inMinutes, 'minute');
    _bell.ringAt(
      sitting.endsAt,
      title: 'The lotus is open',
      text: lamp == null ? minutes : '$minutes with $lamp',
      place: (day: sitting.day, targetId: sitting.targetId),
    );
  }

  /// Null if a new plan has taken the lamp away.
  static String? _lampOf(Sitting sitting, Plan plan) => plan
      .day(sitting.day)
      .targets
      .where((target) => target.id == sitting.targetId)
      .firstOrNull
      ?.text;

  /// The pages tell the owner what cannot be read. The bell needs no words.
  void _leaveIt(Object _, StackTrace _) {}

  /// Stops listening. The bell that is set still rings.
  void dispose() {
    unawaited(_sittingChanges.cancel());
    unawaited(_planChanges.cancel());
  }
}
