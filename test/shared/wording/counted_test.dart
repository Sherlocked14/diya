import 'package:diya/shared/wording/counted.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only one of a thing is singular', () {
    expect(
      [
        for (final n in [0, 1, 2, 23]) counted(n, 'day'),
      ],
      ['0 days', '1 day', '2 days', '23 days'],
    );
  });
}
