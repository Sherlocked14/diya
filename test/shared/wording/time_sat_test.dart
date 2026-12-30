import 'package:diya/shared/wording/time_sat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('time sat reads naturally', () {
    expect(
      [
        for (final n in [1, 59, 60, 61, 80, 120]) timeSat(n),
      ],
      ['1 min', '59 min', '1 h', '1 h 1 min', '1 h 20 min', '2 h'],
    );
  });
}
