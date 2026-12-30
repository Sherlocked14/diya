import 'package:diya/features/journey/domain/target_rules.dart';
import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';

void main() {
  final day = planDay(8);
  final [read, _, build, ...] = day.targets;
  final [first, second, third] = [for (final item in day.reading) item.id];

  bool isLit(PlanTarget target, {Set<String>? lit, Set<String>? read}) =>
      isTargetLit(target, day: day, lit: lit ?? {}, read: read ?? {});

  test('a lamp is lit once its own ID is stored', () {
    expect(isLit(build), isFalse);
    expect(isLit(build, lit: {'d08-push'}), isFalse);
    expect(isLit(build, read: {first, second, third}), isFalse);
    expect(isLit(build, lit: {'d08-build'}), isTrue);
  });

  test('the reading lamp is lit once every item is read', () {
    expect(isLit(read), isFalse);
    expect(isLit(read, read: {first, second}), isFalse);
    expect(isLit(read, lit: {'d08-read'}), isFalse);
    expect(isLit(read, read: {first, second, third, 'other'}), isTrue);
  });

  test('lighting a lamp stores what makes it lit', () async {
    final journey = FakeJourneyRepository();
    await saveLit(journey, build, day: day, isLit: true);
    await saveLit(journey, read, day: day, isLit: false);
    expect(journey.saves, [
      (day: 8, target: 'd08-build', lit: true),
      (day: 8, items: '$first $second $third', read: false),
    ]);
  });
}
