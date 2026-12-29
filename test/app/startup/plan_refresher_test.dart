import 'package:clock/clock.dart';
import 'package:diya/app/startup/plan_refresher.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_repositories.dart';
import '../../helpers/lifecycle.dart';

void main() {
  late FakePlanRepository plan;
  late DateTime now;

  void check(
    String description,
    void Function(void Function(Duration) comeBackAfter) body,
  ) => testWidgets(description, (tester) async {
    plan = FakePlanRepository();
    now = DateTime(2027, 1, 8, 9);
    withClock(Clock(() => now), () {
      addTearDown(PlanRefresher(plan).dispose);
      body((away) {
        now = now.add(away);
        leaveAndComeBack(tester);
      });
    });
  });

  check('it looks for a newer plan at once', (_) {
    expect(plan.refreshes, 1);
  });

  check('coming back within the hour asks for nothing', (comeBackAfter) {
    comeBackAfter(const Duration(minutes: 30));
    comeBackAfter(const Duration(minutes: 29));
    expect(plan.refreshes, 1);
  });

  check('coming back after an hour looks again, once', (comeBackAfter) {
    comeBackAfter(const Duration(minutes: 61));
    expect(plan.refreshes, 2);
    comeBackAfter(const Duration(minutes: 59));
    expect(plan.refreshes, 2);
    comeBackAfter(const Duration(minutes: 1));
    expect(plan.refreshes, 3);
  });

  check('a clock that was set back does not put it off', (comeBackAfter) {
    comeBackAfter(const Duration(days: -2));
    expect(plan.refreshes, 2);
    comeBackAfter(const Duration(minutes: 59));
    expect(plan.refreshes, 2);
    comeBackAfter(const Duration(minutes: 1));
    expect(plan.refreshes, 3);
  });

  testWidgets('it stops with the app', (tester) async {
    plan = FakePlanRepository();
    now = DateTime(2027, 1, 8, 9);
    withClock(Clock(() => now), () {
      PlanRefresher(plan).dispose();
      now = now.add(const Duration(days: 1));
      leaveAndComeBack(tester);
    });
    expect(plan.refreshes, 1);
  });
}
