import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/make_bell.dart';

void main() {
  const header = 44;

  List<int> samplesOf(Uint8List wav) => [
    for (var i = header; i < wav.length; i += 2)
      ByteData.sublistView(wav).getInt16(i, Endian.little),
  ];

  test('the bell in the app is the one this makes', () {
    final made = bellWav();
    final kept = File(bellPath).readAsBytesSync();
    expect(kept.sublist(0, header), made.sublist(0, header));

    final (ours, theirs) = (samplesOf(made), samplesOf(kept));
    expect(theirs, hasLength(ours.length));
    // Another computer may round the last bit of a sine differently.
    for (var i = 0; i < ours.length; i++) {
      expect(theirs[i], closeTo(ours[i], 1), reason: 'sample $i');
    }
  });

  test('it begins and ends in silence, and is never loud', () {
    final samples = samplesOf(bellWav());
    expect(samples, hasLength(99225));
    expect(samples.first, 0);
    expect(samples.last, closeTo(0, 1));
    final loudest = samples
        .map((sample) => sample.abs())
        .reduce((a, b) => a > b ? a : b);
    expect(loudest, closeTo(0.6 * 32767, 1));
  });
}
