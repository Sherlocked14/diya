import 'package:equatable/equatable.dart';

/// One stretch of work on one lamp.
///
/// Its time is worked out from when it began, so nothing has to run while the
/// app is closed.
class Sitting extends Equatable {
  const new({
    required this.day,
    required this.targetId,
    required this.beganAt,
    required this.length,
    required this.before,
    required this.stoppedAt,
  });

  static const minLength = Duration(minutes: 1);
  static const maxLength = Duration(hours: 4);

  /// A new sitting shorter than this was only a slip of the finger.
  static const _shortest = Duration(minutes: 1);

  final int day;
  final String targetId;
  final DateTime beganAt;

  /// The length that was set, also if this one went on after a pause.
  final Duration length;

  /// What was already done when this one went on after a pause.
  final Duration before;

  /// Null until something stops it, even if it has ended by itself.
  final DateTime? stoppedAt;

  /// When it is done, unless it is stopped before.
  DateTime get endsAt => beganAt.add(length - before);

  /// The time of this sitting alone, without what was done [before].
  Duration timeAt(DateTime now) {
    final time = (stoppedAt ?? now).difference(beganAt);
    final left = length - before;
    // The phone's clock may have been moved back since it began.
    if (time.isNegative) return Duration.zero;
    return time > left ? left : time;
  }

  /// How much of its [length] is done.
  Duration progressAt(DateTime now) => before + timeAt(now);

  Duration leftAt(DateTime now) => length - progressAt(now);

  /// Rounded up, so it only says 0 when nothing is left.
  int minutesLeftAt(DateTime now) =>
      (leftAt(now).inMicroseconds / Duration.microsecondsPerMinute).ceil();

  bool isDoneAt(DateTime now) => progressAt(now) >= length;

  bool isRunningAt(DateTime now) => stoppedAt == null && !isDoneAt(now);

  /// Whether it is worth keeping. One that went on after a pause always is,
  /// because it holds what was done [before].
  bool countsAt(DateTime now) =>
      before > Duration.zero || timeAt(now) >= _shortest;

  @override
  List<Object?> get props => [
    day,
    targetId,
    beganAt,
    length,
    before,
    stoppedAt,
  ];
}
