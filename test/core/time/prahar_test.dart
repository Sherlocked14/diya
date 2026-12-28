import 'package:diya/core/time/prahar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const starts = {
    Prahar.malkauns: 0,
    Prahar.lalit: 3,
    Prahar.bhairav: 6,
    Prahar.todi: 9,
    Prahar.sarang: 12,
    Prahar.bhimpalasi: 15,
    Prahar.yaman: 18,
    Prahar.bihag: 21,
  };

  for (final MapEntry(key: prahar, value: hour) in starts.entries) {
    test('${prahar.name} runs for three hours from $hour:00', () {
      expect(Prahar.at(DateTime(2027, 1, 1, hour)), prahar);
      expect(Prahar.at(DateTime(2027, 1, 1, hour + 2, 59)), prahar);
    });
  }

  const captions = {
    Prahar.malkauns: 'Malkauns, the raga of midnight',
    Prahar.lalit: 'Lalit, before the sun',
    Prahar.bhairav: 'Bhairav, the raga of dawn',
    Prahar.todi: 'Todi, for late morning',
    Prahar.sarang: 'Sarang, for the high sun',
    Prahar.bhimpalasi: 'Bhimpalasi, for the long afternoon',
    Prahar.yaman: 'Yaman, the raga of evening',
    Prahar.bihag: 'Bihag, for the settled night',
  };

  test('every prahar has its caption', () {
    expect({for (final p in Prahar.values) p: p.caption}, captions);
  });
}
