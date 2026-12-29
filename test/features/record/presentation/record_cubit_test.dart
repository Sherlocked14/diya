import 'package:clock/clock.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/features/record/presentation/cubits/record_cubit.dart';
import 'package:diya/features/record/presentation/cubits/record_entry.dart';
import 'package:diya/features/record/presentation/cubits/record_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_repositories.dart';
import '../../../helpers/plan_days.dart';

void main() {
  late FakePlanRepository plan;
  late FakeJourneyRepository journey;
  late DateTime now;
  late MomentCubit moment;
  late RecordCubit cubit;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    plan = FakePlanRepository();
    journey = FakeJourneyRepository();
    now = DateTime(2027, 1, 3, 20);
    withClock(Clock(() => now), () {
      moment = MomentCubit();
      cubit = RecordCubit(plan, journey, moment);
    });
    addTearDown(moment.close);
    addTearDown(cubit.close);
  });

  RecordReady ready() => cubit.state as RecordReady;

  test('waits for the plan and the journey', () async {
    expect(cubit.state, const RecordLoading());
    journey.deliver(begun());
    await pumpEventQueue();
    expect(cubit.state, const RecordLoading());
    plan.deliver();
    await pumpEventQueue();
    expect(ready().entries, isEmpty);
  });

  test('lists the days closed in the app, newest first', () async {
    plan.deliver();
    journey.deliver(
      begun(
        logs: {
          4: closedLog(4, on: 1, copy: planDay(4), hours: 9, line: 'First'),
          5: closedLog(5, on: 2, copy: planDay(5, title: 'As it was')),
          6: reopenedLog(6, hours: 12, line: 'Not over'),
        },
      ),
    );
    await pumpEventQueue();
    expect(ready().entries, [
      const RecordEntry(day: 5, title: 'As it was', hours: 8, line: ''),
      RecordEntry(day: 4, title: planDay(4).title, hours: 9, line: 'First'),
    ]);
    expect(ready().hours, 17);
  });

  test('takes the title from the plan if the copy cannot be read', () async {
    plan.deliver(planWith(planDay(4, title: 'New name')));
    journey.deliver(begun(logs: {4: closedLog(4, on: 1)}));
    await pumpEventQueue();
    expect(ready().entries.single.title, 'New name');
  });

  test('follows a plan that arrives later', () async {
    plan.deliver();
    journey.deliver(begun(logs: {4: closedLog(4, on: 1)}));
    await pumpEventQueue();
    expect(ready().entries.single.title, planDay(4).title);
    plan.deliver(planWith(planDay(4, title: 'New name')));
    await pumpEventQueue();
    expect(ready().entries.single.title, 'New name');
  });

  test('follows changes and the date', () async {
    plan.deliver();
    journey.deliver(begun());
    await pumpEventQueue();
    expect(ready().status.drift, 2);
    journey.deliver(begun(logs: {4: closedLog(4, on: 3, copy: planDay(4))}));
    await pumpEventQueue();
    expect(ready().entries, hasLength(1));
    expect(ready().status.drift, 2);
    now = DateTime(2027, 1, 4, 4);
    withClock(Clock(() => now), moment.refresh);
    await pumpEventQueue();
    expect(ready().status.position, 5);
  });

  test('fails only if nothing has been shown, and can try again', () async {
    plan.deliver();
    journey.fail();
    await pumpEventQueue();
    expect(cubit.state, const RecordFailed());
    journey.deliverToNext(begun());
    withClock(Clock(() => now), cubit.retry);
    await pumpEventQueue();
    final shown = ready();
    expect(journey.listeners, 1);
    journey.fail();
    await pumpEventQueue();
    cubit.retry();
    expect(cubit.state, shown);
  });

  test('lets go of everything when it closes', () async {
    await cubit.close();
    expect((plan.listeners, journey.listeners), (0, 0));
    moment.refresh();
  });
}
