import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/features/plan/domain/repositories/plan_repository.dart';
import 'package:flutter/widgets.dart';

/// Looks for a newer plan at once, and again when the owner comes back later.
/// Android can keep the app in memory for days.
class PlanRefresher {
  new(this._plans) {
    _lifecycle = AppLifecycleListener(onResume: _refreshIfDue);
    _refresh();
  }

  static const _pause = Duration(hours: 1);

  final PlanRepository _plans;
  late final AppLifecycleListener _lifecycle;
  late DateTime _lastBegun;

  void _refresh() {
    _lastBegun = clock.now();
    unawaited(_plans.refresh());
  }

  void _refreshIfDue() {
    final since = clock.now().difference(_lastBegun);
    // The clock was set back, so nobody knows how long it has been.
    if (since >= _pause || since.isNegative) _refresh();
  }

  void dispose() => _lifecycle.dispose();
}
