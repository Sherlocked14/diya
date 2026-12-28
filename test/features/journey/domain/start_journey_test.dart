import 'package:clock/clock.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/time/app_date.dart';
import 'package:diya/features/journey/domain/usecases/start_journey.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';

void main() {
  late FakeJourneyRepository journey;
  late StartJourney startJourney;

  setUp(() {
    journey = FakeJourneyRepository();
    startJourney = StartJourney(journey);
  });

  for (final day in [1, 4, 23]) {
    test('the journey can start on Day $day', () async {
      expect(await startJourney(day), const Ok<void>(null));
      expect(journey.starts.single.firstDay, day);
    });
  }

  for (final day in [-1, 0, 24]) {
    test('the journey cannot start on Day $day', () async {
      expect(await startJourney(day), isA<Err<void>>());
      expect(journey.starts, isEmpty);
    });
  }

  test('starting at 1:30 am counts for the evening before', () async {
    await withClock(
      Clock.fixed(DateTime(2027, 1, 5, 1, 30)),
      () => startJourney(4),
    );
    expect(journey.starts.single.on, const AppDate(2027, 1, 4));
  });

  for (final (kind, fail) in <(String, Future<void> Function())>[
    ('exception', () async => throw Exception('disk full')),
    ('error', () async => throw StateError('closed')),
  ]) {
    test('an $kind from storage is a failure', () async {
      journey.onStart = fail;
      expect(await startJourney(4), isA<Err<void>>());
    });
  }
}
