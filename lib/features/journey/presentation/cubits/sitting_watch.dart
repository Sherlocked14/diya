import 'dart:async';

import 'package:clock/clock.dart';
import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:flutter/widgets.dart';

/// Tells of every change to the sittings, and each time the one that runs has a
/// minute less left. Stands still while the app is out of sight.
class SittingWatch {
  new(
    SittingRepository repository, {
    required this.onChange,
    required void Function(Object error, StackTrace stackTrace) onError,
  }) {
    _lifecycle = AppLifecycleListener(onHide: _rest, onShow: _wake);
    _changes = repository.watch().listen((sittings) {
      _sittings = sittings;
      _tell();
    }, onError: onError);
  }

  final void Function(List<Sitting> sittings) onChange;

  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<List<Sitting>> _changes;

  List<Sitting>? _sittings;
  Timer? _timer;
  bool _isOutOfSight = false;

  void _rest() {
    _isOutOfSight = true;
    _timer?.cancel();
  }

  void _wake() {
    _isOutOfSight = false;
    _tell();
  }

  void _tell() {
    final sittings = _sittings;
    if (sittings == null) return;
    _waitForNextMinute(sittings);
    onChange(sittings);
  }

  void _waitForNextMinute(List<Sitting> sittings) {
    _timer?.cancel();
    if (_isOutOfSight) return;
    final now = clock.now();
    final running = runningSitting(sittings, now);
    if (running == null) return;
    final next = Duration(minutes: running.minutesLeftAt(now) - 1);
    _timer = Timer(running.leftAt(now) - next, _tell);
  }

  void close() {
    _timer?.cancel();
    _lifecycle.dispose();
    unawaited(_changes.cancel());
  }
}
