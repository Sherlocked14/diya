import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/core/time/moment.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Follows the phone's clock, telling the app only when the prahar or the date
/// changes.
class MomentCubit extends Cubit<Moment> {
  new() : super(Moment.at(clock.now())) {
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    // The timer stands still while the phone sleeps.
    _lifecycle = AppLifecycleListener(onResume: refresh);
  }

  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;

  void refresh() {
    if (isClosed) return;
    final now = Moment.at(clock.now());
    // A cubit's first emit goes out even when nothing has changed.
    if (now != state) emit(now);
  }

  @override
  Future<void> close() async {
    if (isClosed) return;
    _timer.cancel();
    _lifecycle.dispose();
    await super.close();
  }
}
