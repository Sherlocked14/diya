import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/day_rules.dart';
import 'package:diya/features/journey/domain/entities/day_log.dart';
import 'package:diya/features/journey/domain/usecases/begin_next_day.dart';
import 'package:diya/features/journey/domain/usecases/close_day.dart';
import 'package:diya/features/journey/domain/usecases/reopen_day.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';

void main() {
  const ok = Ok<void>(null);
  final isErr = isA<Err<void>>();

  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late DateTime now;

  setUp(() {
    plan = FakePlanRepository()..deliver();
    journey = FakeJourneyRepository()..deliver(begun(firstDay: 8));
    now = DateTime(2027, 1, 1, 22);
  });

  Future<Result<void>> close({int day = 8, int hours = 8, String line = ''}) =>
      withClock(
        Clock(() => now),
        () => CloseDay(plan, journey)(day: day, hours: hours, line: line),
      );
  Future<Result<void>> begin() =>
      withClock(Clock(() => now), BeginNextDay(plan, journey).call);
  Future<Result<void>> reopen(int day) => ReopenDay(journey)(day);

  /// Days [from] to [to], all closed on 1 January.
  Map<int, DayLog> closed(int from, int to) => {
    for (var day = from; day <= to; day++) day: closedLog(day, on: 1),
  };

  final failures = <(String, Future<void> Function())>[
    ('exception', () async => throw Exception('disk full')),
    ('error', () async => throw StateError('closed')),
  ];

  group('closing', () {
    AppDate closedOn() =>
        (journey.saves.single
                as ({Object closed, int hours, String line, AppDate on}))
            .on;

    test('closing at 1:30 am counts for the evening before', () async {
      now = DateTime(2027, 1, 5, 1, 30);
      expect(await close(), ok);
      expect(closedOn(), const AppDate(2027, 1, 4));
    });

    for (final (time, date) in [
      (DateTime(2027, 1, 1, 3, 59), const AppDate(2026, 12, 31)),
      (DateTime(2027, 1, 1, 4), const AppDate(2027, 1, 1)),
      (DateTime(2027, 2, 1, 3, 59), const AppDate(2027, 1, 31)),
      (DateTime(2027, 2, 1, 4), const AppDate(2027, 2, 1)),
      (DateTime(2028, 3, 1, 3, 59), const AppDate(2028, 2, 29)),
    ]) {
      test('at $time counts for ${date.iso}', () async {
        now = time;
        expect(await close(), ok);
        expect(closedOn(), date);
      });
    }

    test(
      'saves the hours, the line and the day as the plan has it now',
      () async {
        final renamed = planDay(8, title: 'Renamed');
        plan.deliver(planWith(renamed));
        expect(await close(hours: 11, line: 'यह हो गया'), ok);
        expect(journey.saves, [
          (
            closed: renamed,
            hours: 11,
            line: 'यह हो गया',
            on: const AppDate(2027, 1, 1),
          ),
        ]);
      },
    );

    for (final (typed, saved) in [
      ('  a good day \n', 'a good day'),
      ('', ''),
      ('   ', ''),
    ]) {
      test('saves the line "$typed" as "$saved"', () async {
        expect(await close(line: typed), ok);
        expect((journey.saves.single as dynamic).line, saved);
      });
    }

    for (final (hours, isAllowed) in [
      (-1, false),
      (0, true),
      (16, true),
      (17, false),
    ]) {
      test('$hours hours ${isAllowed ? 'can' : 'cannot'} be saved', () async {
        expect(await close(hours: hours), isAllowed ? ok : isErr);
        expect(journey.saves, hasLength(isAllowed ? 1 : 0));
      });
    }

    test('closing twice does nothing the second time', () async {
      // Resting, on the next morning, and with the next day begun early.
      journey.deliver(begun(firstDay: 8, logs: closed(8, 8)));
      expect(await close(), ok);
      now = DateTime(2027, 1, 2, 4);
      expect(await close(), ok);
      now = DateTime(2027, 1, 1, 22);
      journey.deliver(begun(firstDay: 8, logs: closed(8, 8), begunEarly: {9}));
      expect(await close(), ok);
      expect(journey.saves, isEmpty);
    });

    test('is only for the open day', () async {
      for (final day in [0, 7, 9, 23, 24]) {
        expect(await close(day: day), isErr, reason: 'day $day');
      }
      // While resting, the next day has not opened.
      journey.deliver(begun(firstDay: 8, logs: closed(8, 8)));
      expect(await close(day: 9), isErr);
      expect(journey.saves, isEmpty);
    });

    test('works for a day begun early, and for one reopened', () async {
      journey.deliver(begun(firstDay: 8, logs: closed(8, 8), begunEarly: {9}));
      expect(await close(day: 9), ok);
      journey.deliver(begun(firstDay: 8, logs: {8: reopenedLog(8)}));
      expect(await close(), ok);
      expect(journey.saves, hasLength(2));
    });

    test('before the journey has begun is a failure', () async {
      journey.deliver(null);
      expect(await close(), isErr);
    });

    test('is a failure when the progress or the plan cannot be read', () async {
      journey.fail();
      expect(await close(), isErr);
      journey.deliver(begun(firstDay: 8));
      plan = FakePlanRepository();
      final result = close();
      await pumpEventQueue();
      plan.fail();
      expect(await result, isErr);
    });

    for (final (kind, fail) in failures) {
      test('is a failure on an $kind from storage', () async {
        journey.onSave = fail;
        expect(await close(), isErr);
      });
    }
  });

  group('reopening', () {
    test('only the most recently closed day can be reopened', () async {
      journey.deliver(begun(logs: closed(4, 8)));
      for (final day in [3, 4, 7, 9]) {
        expect(await reopen(day), isErr, reason: 'day $day');
      }
      expect(journey.saves, isEmpty);
      expect(await reopen(8), ok);
      expect(journey.saves, [(reopened: 8)]);
    });

    test('a day finished before the app cannot be reopened', () async {
      journey.deliver(begun());
      for (final day in [1, 3, 4]) {
        expect(await reopen(day), isErr, reason: 'day $day');
      }
      expect(journey.saves, isEmpty);
    });

    test('is allowed while the next day is open', () async {
      journey.deliver(begun(logs: closed(4, 8), begunEarly: {9}));
      expect(await reopen(8), ok);
    });

    test('then leaves the day before it as the last one closed', () async {
      journey.deliver(begun(logs: {...closed(4, 7), 8: reopenedLog(8)}));
      expect(await reopen(8), isErr);
      expect(await reopen(7), ok);
    });

    test('is allowed for Day 23 once the plan is finished', () async {
      final logs = closed(20, 23);
      journey.deliver(begun(firstDay: 20, logs: logs));
      expect(await reopen(22), isErr);
      expect(await reopen(23), ok);

      const today = AppDate(2027, 1, 9);
      final reopened = statusOf(
        begun(firstDay: 20, logs: {...logs, 23: reopenedLog(23)}),
        totalDays: 23,
        today: today,
      );
      expect(reopened.isComplete, isFalse);
      expect(reopened.isOpen(23), isTrue);
      final again = statusOf(
        begun(firstDay: 20, logs: {...logs, 23: closedLog(23, on: 9)}),
        totalDays: 23,
        today: const AppDate(2027, 2, 1),
      );
      expect(again.isComplete, isTrue);
      expect(again.finishDate, today);
    });

    test(
      'before the journey, or when it cannot be read, is a failure',
      () async {
        journey.deliver(null);
        expect(await reopen(8), isErr);
        journey.fail();
        expect(await reopen(8), isErr);
      },
    );

    for (final (kind, fail) in failures) {
      test('is a failure on an $kind from storage', () async {
        journey
          ..deliver(begun(logs: closed(4, 8)))
          ..onSave = fail;
        expect(await reopen(8), isErr);
      });
    }
  });

  group('beginning the next day', () {
    test('opens it while the last one rests', () async {
      journey.deliver(begun(logs: closed(4, 8)));
      expect(await begin(), ok);
      now = DateTime(2027, 1, 2, 3, 59);
      expect(await begin(), ok);
      expect(journey.saves, [(begun: 9), (begun: 9)]);
    });

    test('does nothing unless the journey is resting', () async {
      expect(await begin(), ok);
      journey.deliver(begun(logs: closed(4, 8), begunEarly: {9}));
      expect(await begin(), ok);
      // The morning has come.
      journey.deliver(begun(logs: closed(4, 8)));
      now = DateTime(2027, 1, 2, 4);
      expect(await begin(), ok);
      now = DateTime(2027, 1, 1, 22);
      journey.deliver(begun(firstDay: 20, logs: closed(20, 23)));
      expect(await begin(), ok);
      journey.deliver(null);
      expect(await begin(), ok);
      expect(journey.saves, isEmpty);
    });

    test('is a failure when the progress cannot be read', () async {
      journey.fail();
      expect(await begin(), isErr);
    });

    for (final (kind, fail) in failures) {
      test('is a failure on an $kind from storage', () async {
        journey
          ..deliver(begun(logs: closed(4, 8)))
          ..onSave = fail;
        expect(await begin(), isErr);
      });
    }
  });
}
