import 'package:diya/core/time/app_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDate.of', () {
    test('still belongs to yesterday just before 4 am', () {
      expect(
        AppDate.of(DateTime(2027, 1, 5, 3, 59)),
        const AppDate(2027, 1, 4),
      );
    });

    test('turns over at 4 am', () {
      expect(AppDate.of(DateTime(2027, 1, 5, 4)), const AppDate(2027, 1, 5));
    });

    test('goes back across a year end', () {
      expect(
        AppDate.of(DateTime(2027, 1, 1, 1, 30)),
        const AppDate(2026, 12, 31),
      );
    });

    // Clocks go from 1 am to 2 am that morning in London, so "four hours
    // earlier" would land on the day before. CI runs in that time zone.
    test('is right on the morning the clocks go forward', () {
      expect(
        AppDate.of(DateTime(2027, 3, 28, 4, 30)),
        const AppDate(2027, 3, 28),
      );
    });
  });

  group('counting days', () {
    test('counts across a month end', () {
      expect(
        const AppDate(2027, 3, 1).daysSince(const AppDate(2027, 2, 27)),
        2,
      );
    });

    test('is negative for a later date', () {
      expect(
        const AppDate(2027, 2, 27).daysSince(const AppDate(2027, 3, 1)),
        -2,
      );
    });

    // Clocks jump forward on 14 March 2027 (America) and 28 March 2027
    // (Europe). A 23 hour day divided as local time would be lost.
    test('counts a short daylight saving day as a whole day', () {
      expect(
        const AppDate(2027, 3, 15).daysSince(const AppDate(2027, 3, 13)),
        2,
      );
      expect(
        const AppDate(2027, 3, 29).daysSince(const AppDate(2027, 3, 27)),
        2,
      );
      expect(const AppDate(2027, 3, 13).addDays(2), const AppDate(2027, 3, 15));
      expect(const AppDate(2027, 3, 27).addDays(2), const AppDate(2027, 3, 29));
    });

    // Covers every daylight saving change in whichever zone runs the test.
    test('moves one day at a time through a whole year', () {
      var date = const AppDate(2027, 1, 1);
      for (var n = 1; n <= 365; n++) {
        final next = date.addDays(1);
        expect(next.daysSince(date), 1, reason: 'after ${date.iso}');
        expect(next.daysSince(const AppDate(2027, 1, 1)), n);
        date = next;
      }
      expect(date, const AppDate(2028, 1, 1));
    });

    test('adds and removes days across a year end', () {
      expect(const AppDate(2026, 12, 31).addDays(1), const AppDate(2027, 1, 1));
      expect(
        const AppDate(2027, 1, 1).addDays(-1),
        const AppDate(2026, 12, 31),
      );
    });

    test('knows which date comes first', () {
      expect(
        const AppDate(2026, 12, 31).isBefore(const AppDate(2027, 1, 1)),
        isTrue,
      );
      expect(
        const AppDate(2027, 1, 1).isBefore(const AppDate(2027, 1, 1)),
        isFalse,
      );
      expect(
        const AppDate(2027, 1, 2).isBefore(const AppDate(2027, 1, 1)),
        isFalse,
      );
    });
  });

  group('iso', () {
    test('pads with zeros', () {
      expect(const AppDate(2027, 1, 5).iso, '2027-01-05');
      expect(const AppDate(987, 11, 30).iso, '0987-11-30');
    });

    test('reads back what it writes', () {
      expect(AppDate.parse('2027-01-05'), const AppDate(2027, 1, 5));
      expect(
        AppDate.parse(const AppDate(2026, 12, 31).iso),
        const AppDate(2026, 12, 31),
      );
    });

    for (final text in [
      '2027-13-01',
      '2027-02-30',
      '2027-00-10',
      '2027-1-5',
      '2027-01-05T23:30:00-10:00',
      'yesterday',
      '',
    ]) {
      test('refuses "$text"', () {
        expect(() => AppDate.parse(text), throwsFormatException);
      });
    }
  });
}
