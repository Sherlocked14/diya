import 'package:diya/app/startup/journey_start.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_repositories.dart';
import '../../helpers/lifecycle.dart';

const _second = Duration(seconds: 1);

void main() {
  late FakeJourneyRepository journey;
  late JourneyStart start;
  late int answers;
  late List<Object> errors;

  void listen({bool willDispose = true}) {
    answers = 0;
    errors = [];
    journey = FakeJourneyRepository();
    start = JourneyStart(
      journey,
      onFirstAnswer: () => answers++,
      onError: (error, _) => errors.add(error),
    );
    if (willDispose) addTearDown(start.dispose);
  }

  testWidgets('it knows nothing until the journey answers', (tester) async {
    listen();
    await tester.pump();
    expect(start.hasBegun, isNull);

    journey.fail();
    await tester.pump(_second * 5);
    expect(start.hasBegun, isNull);
    expect(errors, hasLength(1));
    expect(journey.reads, 1);

    journey.deliver(null);
    await tester.pump();
    expect(start.hasBegun!.value, isFalse);
    expect(answers, 1);
  });

  testWidgets('it tells only of the journey beginning, not of each change', (
    tester,
  ) async {
    listen();
    journey.deliver(null);
    await tester.pump();
    var changes = 0;
    start.hasBegun!.addListener(() => changes++);
    for (var day = 1; day <= 3; day++) {
      journey.deliver(begun(firstDay: day));
      await tester.pump();
    }
    expect(start.hasBegun!.value, isTrue);
    expect(changes, 1);
    expect(answers, 1);
  });

  testWidgets(
    'an error after a good value is read again once, a second later',
    (tester) async {
      listen();
      journey.deliver(begun());
      await tester.pump();
      journey.fail();
      await tester.pump(const Duration(milliseconds: 900));
      expect(journey.reads, 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(journey.reads, 2);
      await tester.pump(_second * 10);

      expect(journey.reads, 2);
      expect(journey.listeners, 1);
      expect(start.hasBegun!.value, isTrue);
      expect(errors, isEmpty);
    },
  );

  testWidgets('and again each time the app returns to the front', (
    tester,
  ) async {
    listen();
    journey.deliver(begun());
    await tester.pump();
    journey.fail();
    await tester.pump(_second);
    for (final reads in [3, 4]) {
      leaveAndComeBack(tester);
      await tester.pump(_second * 5);
      expect(journey.reads, reads);
      expect(journey.listeners, 1);
    }
  });

  testWidgets('a good value ends the reading again', (tester) async {
    listen();
    journey.deliver(null);
    await tester.pump();
    journey.fail();
    await tester.pump();
    journey.deliver(begun());
    await tester.pump(_second * 5);
    leaveAndComeBack(tester);
    await tester.pump();
    expect(journey.reads, 1);

    // A new error starts afresh.
    journey.fail();
    await tester.pump(_second);
    expect(journey.reads, 2);
  });

  testWidgets('it stops when disposed', (tester) async {
    listen(willDispose: false);
    journey.deliver(begun());
    await tester.pump();
    journey.fail();
    await tester.pump();
    start.dispose();
    await tester.pump(_second * 5);
    leaveAndComeBack(tester);
    await tester.pump();
    expect(journey.listeners, 0);
    expect(journey.reads, 1);
  });
}
