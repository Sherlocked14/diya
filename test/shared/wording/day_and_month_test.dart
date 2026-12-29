import 'package:diya/core/time/app_date.dart';
import 'package:diya/shared/wording/day_and_month.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a date is written as its day and month', () {
    expect(dayAndMonth(const AppDate(2027, 1, 9)), '9 January');
    expect(dayAndMonth(const AppDate(2026, 12, 31)), '31 December');
    expect(dayAndMonth(const AppDate(2028, 2, 29)), '29 February');
  });
}
