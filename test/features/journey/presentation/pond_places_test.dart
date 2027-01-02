import 'dart:ui';

import 'package:diya/features/journey/presentation/widgets/pond_places.dart';
import 'package:diya/shared/widgets/pressable.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const minutes = [15, 25, 45, 60, 90, 90, 90, 15, 45, 90, 60, 90];
  final lengths = [for (final each in minutes) Duration(minutes: each)];

  List<Rect> places(int day, int count, double width) =>
      pondPlaces(day: day, lengths: lengths.take(count), width: width);

  test('no two lotuses touch, and each can be tapped', () {
    for (final width in [280.0, 320.0, 360.0, 411.0, 480.0]) {
      for (var day = 1; day <= 23; day++) {
        final all = places(day, 12, width);
        final pond = Offset.zero & Size(width, pondHeight(12));
        for (final (i, place) in all.indexed) {
          final reason = 'day $day, $width wide, number $i';
          expect(pond.expandToInclude(place), pond, reason: reason);
          expect(
            place.shortestSide,
            greaterThanOrEqualTo(Pressable.minSize),
            reason: reason,
          );
          for (final other in all.skip(i + 1)) {
            expect(place.overlaps(other), isFalse, reason: reason);
          }
        }
      }
    }
  });

  test('a longer sitting leaves a larger one', () {
    double widthOf(int minutes) => pondPlaces(
      day: 8,
      lengths: [Duration(minutes: minutes)],
      width: 400,
    ).single.width;

    expect([15, 90].map(widthOf), [92, 152]);
    final all = [15, 25, 45, 60, 90].map(widthOf).toList();
    expect(all, [...all]..sort());
    expect(all.toSet(), hasLength(5));
    // These can only come from a backup that was changed by hand.
    expect([1, 240].map(widthOf), [92, 152]);
  });

  test('a new one moves nothing', () {
    for (var day = 1; day <= 23; day++) {
      final all = places(day, 12, 360);
      for (var count = 1; count < 12; count++) {
        expect(places(day, count, 360), all.take(count), reason: 'day $day');
      }
    }
  });

  test('no two days look alike', () {
    final all = {
      for (var day = 1; day <= 23; day++) places(day, 4, 360).join(),
    };
    expect(all, hasLength(23));
  });

  test('the pond is as deep as its rows', () {
    expect(pondHeight(2), pondHeight(1));
    expect(pondHeight(3), greaterThan(pondHeight(2)));
  });
}
