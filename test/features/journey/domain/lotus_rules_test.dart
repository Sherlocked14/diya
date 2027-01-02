import 'package:diya/features/journey/domain/entities/sitting.dart';
import 'package:diya/features/journey/domain/lotus_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_sitting_repository.dart';

void main() {
  final ten = DateTime(2027, 1, 8, 10);
  DateTime after(int minutes) => ten.add(Duration(minutes: minutes));

  /// The lamp, the minutes kept, and the length of each lotus.
  List<(String, int, int)> lotuses(List<Sitting> sittings, {int at = 600}) => [
    for (final lotus in lotusesOf(sittings, after(at)))
      (lotus.targetId, lotus.kept.inMinutes, lotus.length.inMinutes),
  ];

  test('each sitting leaves one, in the order they were begun', () {
    expect(
      lotuses([
        sittingAt(ten),
        sittingAt(after(50), targetId: 'd08-practise', minutes: 25),
        sittingAt(after(80)),
      ]),
      [('d08-build', 45, 45), ('d08-practise', 25, 25), ('d08-build', 45, 45)],
    );
    expect(lotuses([]), isEmpty);
  });

  test('paused and gone on twice is one, counted once', () {
    final sittings = [
      sittingAt(ten, stopped: 19),
      sittingAt(after(60), before: 19, stopped: 11),
      sittingAt(after(120), before: 30),
    ];
    final lotus = lotusesOf(sittings, after(600)).single;
    expect(lotus.kept, const Duration(minutes: 45));
    expect(lotus.openness, 1);
    expect(lotus.isOpen, isTrue);
  });

  test('a new one after a pause is another', () {
    expect(lotuses([sittingAt(ten, stopped: 19), sittingAt(after(60))]), [
      ('d08-build', 19, 45),
      ('d08-build', 45, 45),
    ]);
  });

  test('going on keeps its place', () {
    expect(
      lotuses([
        sittingAt(ten, stopped: 19),
        sittingAt(after(20), targetId: 'd08-practise', minutes: 15),
        sittingAt(after(60), before: 19),
      ]),
      [('d08-build', 45, 45), ('d08-practise', 15, 15)],
    );
  });

  test('the same lamp on another day is another lotus', () {
    final all = lotusesOf([
      sittingAt(ten, stopped: 19),
      sittingAt(after(60), day: 9, before: 5, stopped: 5),
    ], after(600));
    expect(
      [for (final lotus in all) (lotus.day, lotus.kept.inMinutes)],
      [(8, 19), (9, 10)],
    );
  });

  test('a paused one is as open as it got', () {
    final sitting = sittingAt(ten, minutes: 60, stopped: 15);
    final lotus = lotusesOf([sitting], after(600)).single;
    expect(lotus.openness, 0.25);
    expect(lotus.isOpen, isFalse);
  });

  test('the one that opens grows with the time', () {
    final sitting = sittingAt(ten, minutes: 60);
    for (final (at, openness) in [(15, 0.25), (30, 0.5), (60, 1.0), (90, 1)]) {
      expect(lotusesOf([sitting], after(at)).single.openness, openness);
    }
  });

  test('there is none in its first minute, which can still be undone', () {
    final sitting = sittingAt(ten);
    final minute = after(1);
    expect(
      lotusesOf([sitting], minute.subtract(const Duration(seconds: 1))),
      isEmpty,
    );
    expect(lotusesOf([sitting], minute), hasLength(1));
  });

  test('a clock that was moved back takes nothing that was done', () {
    final sittings = [
      sittingAt(ten, stopped: 19),
      sittingAt(after(60), before: 19),
      sittingAt(after(30), targetId: 'd08-practise', stopped: 15),
    ];
    expect(lotuses(sittings, at: -600), [
      ('d08-build', 19, 45),
      ('d08-practise', 15, 45),
    ]);
    expect(lotuses([sittingAt(ten)], at: -600), isEmpty);
  });

  test('one that goes on without a first part is a lotus of its own', () {
    expect(lotuses([sittingAt(ten, before: 20, stopped: 5)]), [
      ('d08-build', 25, 45),
    ]);
  });
}
