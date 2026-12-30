import 'dart:async';

import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/repositories/sitting_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sittings whose stream the test controls. It says nothing until told to, and
/// tells a new listener what it said last.
class FakeSittingRepository extends Fake implements SittingRepository {
  final _listeners = <MultiStreamController<List<Sitting>>>{};
  void Function(MultiStreamController<List<Sitting>>)? _last;

  int get listeners => _listeners.length;

  /// Every call that changes a sitting, in order.
  final List<Object> saves = [];

  /// What those calls do after they are recorded.
  Future<void> Function() onSave = () async {};

  void deliver(List<Sitting> sittings) => _tell((to) => to.add(sittings));

  void fail() => _tell((to) => to.addError(StateError('unreadable')));

  void _tell(void Function(MultiStreamController<List<Sitting>>) say) {
    _last = say;
    _listeners.toList().forEach(say);
  }

  @override
  Stream<List<Sitting>> watch() => Stream.multi((listener) {
    _listeners.add(listener);
    listener.onCancel = () => _listeners.remove(listener);
    _last?.call(listener);
  });

  @override
  Future<void> begin({
    required int day,
    required String targetId,
    required Duration length,
  }) => _save((day: day, target: targetId, minutes: length.inMinutes));

  @override
  Future<void> goOn({required int day, required String targetId}) =>
      _save((day: day, wentOn: targetId));

  @override
  Future<void> pause() => _save('pause');

  Future<void> _save(Object call) {
    saves.add(call);
    return onSave();
  }
}

/// One of [minutes] with a lamp of day 8, begun at [beganAt]. The minutes
/// [before] were already done, and it was paused after [stopped] more.
Sitting sittingAt(
  DateTime beganAt, {
  String targetId = 'd08-build',
  int day = 8,
  int minutes = 45,
  int before = 0,
  int? stopped,
}) => Sitting(
  day: day,
  targetId: targetId,
  beganAt: beganAt,
  length: Duration(minutes: minutes),
  before: Duration(minutes: before),
  stoppedAt: stopped == null ? null : beganAt.add(Duration(minutes: stopped)),
);
