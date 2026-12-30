import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/sitting_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ten = DateTime(2027, 1, 8, 10);
  final evening = DateTime(2027, 1, 8, 20);
  Duration minutes(int minutes) => Duration(minutes: minutes);

  Sitting sitting(
    String targetId, {
    required int stopped,
    int day = 8,
    int before = 0,
  }) => Sitting(
    day: day,
    targetId: targetId,
    beganAt: ten,
    length: minutes(45),
    before: minutes(before),
    stoppedAt: ten.add(minutes(stopped)),
  );

  final all = [
    sitting('d08-build', stopped: 30),
    sitting('d08-build', before: 30, stopped: 15),
    sitting('d08-practise', stopped: 20),
    sitting('d09-build', day: 9, stopped: 25),
  ];

  test('the time of a lamp is all its sittings, with nothing counted '
      'twice', () {
    expect(
      timeKept(all, day: 8, now: evening, targetId: 'd08-build'),
      minutes(45),
    );
  });

  test('the time of a day is that of all its lamps', () {
    expect(timeKept(all, day: 8, now: evening), minutes(65));
  });

  test('without sittings there is none', () {
    expect(timeKept(const [], day: 8, now: evening), Duration.zero);
  });
}
