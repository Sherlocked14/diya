import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Where Android looks for the sound of the bell.
const bellPath = 'android/app/src/main/res/raw/bell.wav';

const _rate = 22050;
const _seconds = 4.5;

/// Of the lowest tone, in hertz.
const _pitch = 330.0;

const _loudest = 0.6;

/// The tones that sound together, each fading in its own time. The pairs that
/// lie close to each other make it waver, like a singing bowl.
const List<({double fade, double loudness, double ratio})> _tones = [
  (ratio: 1, loudness: 1, fade: 1.6),
  (ratio: 1.004, loudness: 0.7, fade: 1.6),
  (ratio: 2.71, loudness: 0.42, fade: 0.9),
  (ratio: 2.722, loudness: 0.25, fade: 0.9),
  (ratio: 5.15, loudness: 0.14, fade: 0.4),
  (ratio: 8.2, loudness: 0.05, fade: 0.18),
];

/// Writes the bell again, after a change to its tones.
///
/// Android keeps the sound of a notification channel for good, so a phone that
/// has rung the old one needs a new channel in LotusBell.kt as well.
void main() => File(bellPath)
  ..createSync(recursive: true)
  ..writeAsBytesSync(bellWav());

/// The bell as a WAV file with one channel of 16 bits.
Uint8List bellWav() {
  final wave = [for (var i = 0; i < _rate * _seconds; i++) _waveAt(i / _rate)];
  final peak = wave.map((value) => value.abs()).reduce(max);
  final samples = Int16List.fromList([
    for (final value in wave) (value / peak * _loudest * 32767).round(),
  ]);
  return (BytesBuilder()
        ..add(_header(samples.lengthInBytes))
        ..add(_littleEndian(samples)))
      .toBytes();
}

double _waveAt(double time) {
  // Neither end may click.
  final edges = min(1, time / 0.012) * min(1, (_seconds - time) / 0.4);
  return edges *
      _tones.fold(0, (sum, tone) {
        final faded = tone.loudness * exp(-time / tone.fade);
        return sum + faded * sin(2 * pi * _pitch * tone.ratio * time);
      });
}

Uint8List _littleEndian(Int16List samples) {
  final data = ByteData(samples.lengthInBytes);
  for (final (i, sample) in samples.indexed) {
    data.setInt16(i * 2, sample, Endian.little);
  }
  return data.buffer.asUint8List();
}

Uint8List _header(int bytes) {
  final data = ByteData(44);
  void word(int at, String text) {
    for (final (i, unit) in text.codeUnits.indexed) {
      data.setUint8(at + i, unit);
    }
  }

  word(0, 'RIFF');
  data.setUint32(4, 36 + bytes, Endian.little);
  word(8, 'WAVEfmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  word(36, 'data');
  data.setUint32(40, bytes, Endian.little);
  return data.buffer.asUint8List();
}
