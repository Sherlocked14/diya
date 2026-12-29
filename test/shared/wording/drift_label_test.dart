import 'package:diya/shared/wording/drift_label.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the drift is said in words up to nine', () {
    expect(driftLabel(0), 'On time');
    expect(driftLabel(1), 'One day behind');
    expect(driftLabel(2), 'Two days behind');
    expect(driftLabel(9), 'Nine days behind');
    expect(driftLabel(10), '10 days behind');
    expect(driftLabel(12), '12 days behind');
    expect(driftLabel(-1), 'One day ahead');
    expect(driftLabel(-3), 'Three days ahead');
    expect(driftLabel(-11), '11 days ahead');
  });
}
