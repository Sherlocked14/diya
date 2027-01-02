import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ten = DateTime(2027, 1, 8, 10);
  DateTime at(int minute) => ten.add(Duration(minutes: minute));

  /// One of [minutes] that began at ten, [before] of them already done.
  Sitting sitting({int minutes = 45, int before = 0, int? stopped}) => Sitting(
    day: 8,
    targetId: 'd08-build',
    beganAt: ten,
    length: Duration(minutes: minutes),
    before: Duration(minutes: before),
    stoppedAt: stopped == null ? null : at(stopped),
  );

  void expectAt(
    int minute,
    Sitting sitting, {
    required int time,
    required int progress,
    bool isRunning = false,
    bool isDone = false,
  }) {
    final now = at(minute);
    expect(sitting.timeAt(now), Duration(minutes: time));
    expect(sitting.progressAt(now), Duration(minutes: progress));
    expect(sitting.isRunningAt(now), isRunning);
    expect(sitting.isDoneAt(now), isDone);
  }

  test('counts from its beginning', () {
    expectAt(0, sitting(), time: 0, progress: 0, isRunning: true);
    expectAt(26, sitting(), time: 26, progress: 26, isRunning: true);
  });

  test('ends by itself at its length', () {
    expectAt(45, sitting(), time: 45, progress: 45, isDone: true);
    expectAt(600, sitting(), time: 45, progress: 45, isDone: true);
  });

  test('stops where it was paused', () {
    expectAt(600, sitting(stopped: 30), time: 30, progress: 30);
  });

  test('goes on from what was already done', () {
    final second = sitting(before: 30);
    expectAt(10, second, time: 10, progress: 40, isRunning: true);
    expectAt(600, second, time: 15, progress: 45, isDone: true);
  });

  test('ends when its length is reached', () {
    expect(sitting().endsAt, at(45));
    expect(sitting(before: 19).endsAt, at(26));
  });

  test('never counts less than nothing', () {
    expectAt(-60, sitting(), time: 0, progress: 0, isRunning: true);
    expectAt(-60, sitting(before: 30), time: 0, progress: 30, isRunning: true);
    expectAt(10, sitting(stopped: -60), time: 0, progress: 0);
  });

  test('never counts more than its length', () {
    expectAt(0, sitting(stopped: 600), time: 45, progress: 45, isDone: true);
  });

  test('minutes left are rounded up', () {
    for (final (seconds, left) in [
      (0, 45),
      (1, 45),
      (59, 45),
      (60, 44),
      (44 * 60, 1),
      (45 * 60 - 1, 1),
      (45 * 60, 0),
    ]) {
      final now = ten.add(Duration(seconds: seconds));
      expect(sitting().minutesLeftAt(now), left, reason: 'after $seconds s');
    }
    expect(sitting(before: 30).minutesLeftAt(at(5)), 10);
  });

  test('a new one counts from its first minute', () {
    expect(sitting().countsAt(ten.add(const Duration(seconds: 59))), isFalse);
    expect(sitting().countsAt(at(1)), isTrue);
  });

  test('one that went on always counts', () {
    expect(sitting(before: 30).countsAt(ten), isTrue);
  });

  test('is the same when the clocks change', () {
    // Clocks in London go forward half an hour after this.
    final beganAt = DateTime.utc(2027, 3, 28, 0, 30);
    final sitting = Sitting(
      day: 8,
      targetId: 'd08-build',
      beganAt: beganAt.toLocal(),
      length: const Duration(hours: 4),
      before: Duration.zero,
      stoppedAt: null,
    );
    final now = beganAt.add(const Duration(minutes: 45)).toLocal();
    expect(sitting.timeAt(now), const Duration(minutes: 45));
  });
}
