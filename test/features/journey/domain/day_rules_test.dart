import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/journey_status.dart';
import 'package:flutter_test/flutter_test.dart';

/// Day 4 begins on 1 January. [closed] maps a day to the January date it was
/// closed on, and [today] is a January date too.
JourneyStatus status(
  Map<int, int> closed, {
  required int today,
  Set<int> begun = const {},
}) => evaluateJourney(
  startedOn: const AppDate(2027, 1, 1),
  firstDay: 4,
  totalDays: 23,
  closedOn: {
    for (final MapEntry(:key, :value) in closed.entries)
      key: AppDate(2027, 1, value),
  },
  begunEarly: begun,
  today: AppDate(2027, 1, today),
);

void main() {
  // closed, today, begun, position, drift, resting, finish
  final cases = <String, (Map<int, int>, int, Set<int>, int, int, bool, int)>{
    'first morning': ({}, 1, {}, 4, 0, false, 20),
    'not closed overnight': ({}, 2, {}, 4, 1, false, 21),
    'closed on time, resting': ({4: 1}, 1, {}, 4, 0, true, 20),
    'next day opens in the morning': ({4: 1}, 2, {}, 5, 0, false, 20),
    'begun early': ({4: 1}, 1, {5}, 5, -1, false, 19),
    'late close, then begin': ({4: 2}, 2, {5}, 5, 0, false, 20),
  };

  for (final MapEntry(key: name, value: row) in cases.entries) {
    test(name, () {
      final (closed, today, begun, position, drift, resting, finish) = row;
      final s = status(closed, today: today, begun: begun);

      expect(s.position, position);
      expect(s.calendarDay, 3 + today);
      expect(s.drift, drift);
      expect(s.isResting, resting);
      expect(s.isComplete, isFalse);
      expect(s.finishDate, AppDate(2027, 1, finish));
    });
  }

  test('clock moved backwards keeps the day closed', () {
    final s = status({4: 10}, today: 9);

    expect(s.position, 4);
    expect(s.isResting, isTrue);
  });

  test('after Day 23 the drift and finish date stop moving', () {
    final closed = {for (var d = 4; d <= 23; d++) d: d - 3};
    final s = status(closed, today: 28);

    expect(s.isComplete, isTrue);
    expect(s.isResting, isFalse);
    expect(s.position, 23);
    expect(s.calendarDay, 23);
    expect(s.drift, 0);
    expect(s.finishDate, const AppDate(2027, 1, 20));
  });

  test('Day 23 is open, not finished, until it is closed', () {
    final closed = {for (var d = 4; d <= 22; d++) d: d - 3};
    final s = status(closed, today: 20);

    expect(s.position, 23);
    expect(s.isComplete, isFalse);
    expect(s.drift, 0);
    expect(s.finishDate, const AppDate(2027, 1, 20));
  });

  test('finishing late stays late', () {
    final closed = {for (var d = 4; d <= 23; d++) d: 22};
    final s = status(closed, today: 28);

    expect(s.drift, 2);
    expect(s.finishDate, const AppDate(2027, 1, 22));
  });

  test('closing a day that was begun early rests again', () {
    final s = status({4: 1, 5: 1}, today: 1, begun: {5});

    expect(s.position, 5);
    expect(s.isResting, isTrue);
  });

  test('a day left open is never skipped', () {
    final s = status({4: 1, 6: 1}, today: 2);

    expect(s.position, 5);
    expect(s.isResting, isFalse);
  });

  test('the same facts give an equal status', () {
    expect(status({4: 1}, today: 1), status({4: 1}, today: 1));
  });
}
